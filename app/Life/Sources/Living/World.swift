// simulation/world.py: entities and their components. Python keeps a table for each component; here each entity holds its own, typed, because that
// is what makes a week short. What is in them, and how it is saved, is the same. What is looked at in every second is in a `Row` of plain values.
//
// An id is a whole number, 0 is the world itself and stands for nobody wherever somebody could be missing. A definition is its place among the
// names (`Def`), and -1 is none. A level that isn't there is not a number.

//
// It is never called `ID`: inside everything `Identifiable` that is already the name of something else (app/README.md, "One trap").
typealias EntityID = Int
let nobody: EntityID = 0

/// What took part in something: who has which role.
struct Roles: Equatable {
    var doer = nobody, other = nobody, thing = nobody, tool = nobody, place = nobody
    /// The rivals of a contest, by their place in `World.contests`, or -1 when it is none.
    var rivals = none
    @inline(__always) subscript(_ r: RoleList.Place) -> EntityID {
        switch r { case .doer: doer; case .other: other; case .thing: thing; case .tool: tool; case .place: place; default: nobody }
    }
    @inline(__always) func at(_ place: EntityID) -> Roles { var new = self; new.place = place; return new }
}

/// Exactly one of in a place, inside a thing or held by somebody. What is gone is nowhere.
enum Where: Equatable {
    case nowhere, inPlace(EntityID), inside(EntityID), heldBy(EntityID)
    var place: EntityID { if case .inPlace(let p) = self { p } else { nobody } }
    var thing: EntityID { if case .inside(let t) = self { t } else { nobody } }
    var holder: EntityID { if case .heldBy(let h) = self { h } else { nobody } }
}

/// A cue: an entity by its id, or a definition, which comes after all of those.
typealias Cue = Int
let firstOfDefinitions: Cue = 1 << 40
@inline(__always) func cue(_ d: Def) -> Cue { firstOfDefinitions + d }
@inline(__always) func isSomebody(_ c: Cue) -> Bool { c < firstOfDefinitions }

enum Outcome: String { case completed = "Completed", interrupted = "Interrupted", declined = "Declined", failed = "Failed" }

struct Exposure {
    var signal: Int, source: EntityID, level: Double, emitter: Def, dimensions: Dimensions, roles: Roles
}
struct PushEffect { var state: Int, influence: Def, source: EntityID, amount: Double, dimensions: Dimensions, signal: Int }
struct Activity {
    var serial: EntityID, action: Def, roles: Roles, start: Int, end: Int
    var sign: Def = none; var signer = nobody; var howWell: Double?
    /// What it is the first thing after, if that is something customs grow from (section 10).
    var firstAfter: Def = none
}
struct Intent { var action: Def; var roles: Roles; var settles: Int; var howWell: Double? = nil; var sign: Def = none; var signer = nobody
    /// What they do is stopped first, whatever becomes of this: they had asked to let go.
    var stopsFirst = false
    var firstAfter: Def = none
}
/// How much somebody is in the way of doing something first after something else.
struct Custom { var after: Def, action: Def, level: Double }
struct Standing { var who: EntityID, rank: Int }
struct Occurrence { var serial: EntityID; var event: Def; var roles: Roles; var place: EntityID; var start: Int?; var second: Int; var outcome: Outcome; var standings: [Standing]? }
struct AfterEffect { var serial: EntityID, signal: Int, level: Double, receiver: EntityID, action: Def, roles: Roles, end: Int, dimensions: Dimensions }
struct UnderWay { var serial: EntityID, happening: Def, place: EntityID, roles: Roles, start: Int, end: Int }
struct Passage { var one: EntityID, other: EntityID, kind: Def, openness: Double }
struct Occasion: Hashable { var happening: Def, place: EntityID, who: EntityID, with: EntityID }
struct Ailment: Equatable { var serial: EntityID; var illness: Def; var onset: Int; var saw: Int? = nil; var ended: Int? = nil }
struct DeathRecord { var second: Int; var day: Int?; var of: EntityID?; var ofOldAge: Bool }
struct Bond { var start: Int; var ended: Int? = nil }
struct Relation { var whom: EntityID; var met: Int; var together: Int; var apart: Int; var day: Int?; var bonds: [Bond]? = nil; var turns: Int? = nil
    /// At which hours of the day they have come so far, and how used it is to that, by hour.
    var visits: [VisitHour]? = nil
}
struct VisitHour { var hour: Int, awaited: Double, last: Int }
/// Where a thing was last noticed, or somebody.
struct Sighting { var what: EntityID, place: EntityID, last: Int }
struct Trace {
    var dimension: Int, source: EntityID, cues: [Cue], dose: Double, first: Int, last: Int, bad: Bool
    var signal = none, action: Def = none, sign: Def = none, signer = nobody, partner = nobody
    /// Something came of that answer, good or bad.
    var came = false
}
struct Felt { var state: Int, influence: Def, amount: Double, dimensions: Dimensions, by: EntityID }
/// One action or happening as somebody lived or watched it. It can be in several lists and is one.
final class Experience {
    let serial: EntityID, event: Def, lived: Bool, roles: Roles, partner: EntityID, place: EntityID, start: Int
    var lasted: Int, did: [Felt], standings: [Standing]?
    init(serial: EntityID, event: Def, lived: Bool, roles: Roles, partner: EntityID, place: EntityID, start: Int, lasted: Int = 0, did: [Felt] = [], standings: [Standing]? = nil) {
        self.serial = serial; self.event = event; self.lived = lived; self.roles = roles; self.partner = partner; self.place = place; self.start = start
        self.lasted = lasted; self.did = did; self.standings = standings
    }
    func copy() -> Experience { Experience(serial: serial, event: event, lived: lived, roles: roles, partner: partner, place: place, start: start, lasted: lasted, did: did, standings: standings) }
}

// ---- Genomes and bodies ----

struct Allele { var address: String; var gene: Def; var level: Double; var copiedFrom: String? = nil }
struct Sprout {
    var address: String; var region: Def = none; var on: String?; var along: Double?; var around: Double?; var leaning: Double; var turned: Double; var rolled: Double?; var mirrored: Bool?
    /// What is inherited of a channel or a direction, by its definition, in the order of their names.
    var levels: [(quality: Def, level: Double, starts: Double?)]; var copiedFrom: String? = nil; var copiedFromBlock: Def = none
}
struct Block { var def: Def; var alleles: [Allele]; var sprouts: [Sprout]; var unknowns: [JSON]? }
struct GeneSet { var blocks: [Block]; var unknowns: [JSON]? }
/// Two sets, one from each parent. It never changes.
final class Genome: @unchecked Sendable {
    let sets: [GeneSet?]
    init(_ first: GeneSet?, _ second: GeneSet?) { sets = [first, second] }
}

/// Which of its two variants a body grows from.
enum GrownFrom: String { case first = "First", second = "Second", both = "Both" }

/// How a body is made, which never changes once it has begun: its parts in the order of block, address and side.
final class Frame: @unchecked Sendable {
    struct Part {
        var block: Def; var address: String; var side: String; var region: Def; var on: String?; var along: Double?; var around: Double?; var leaning: Double; var turned: Double; var rolled: Double?
        /// The part it is attached to, and the region where the line of them begins.
        var above = none, begins: Def = none
        var isCore: Bool { region == none && on == nil }
    }
    /// What is asked of a part again and again.
    struct Site { var isCore: Bool, above: Int, begins: Def }
    let parts: [Part], sites: Fixed<Site>
    init(_ given: [Part]) {
        var parts = given
        for i in parts.indices {
            guard let on = parts[i].on else { continue }
            for side in [parts[i].side, "Middle"] where parts[i].above == none { parts[i].above = parts.firstIndex { $0.block == parts[i].block && $0.address == on && $0.side == side } ?? none }
        }
        for i in parts.indices { var at = i, deep = 0; while parts[at].on != nil, parts[at].above != none, deep < 100 { at = parts[at].above; deep += 1 }; parts[i].begins = parts[at].region }
        self.parts = parts
        sites = Fixed(parts.map { Site(isCore: $0.isCore, above: $0.above, begins: $0.begins) })
    }
    deinit { sites.free() }
}

/// What a body has become: by part, and in that by channel and direction. Not a number where a part has no such thing.
final class Body {
    let frame: Frame, size: Int, ways: Int
    /// As they are, and as they were when this step began.
    let measures: UnsafeMutablePointer<Double>, measuresBefore: UnsafeMutablePointer<Double>, evidence: UnsafeMutablePointer<Double>
    /// Another one each time anything in it changes, so that what was read of it can be kept as long as it stays the same.
    var version: Int, versionBefore = -1
    init(_ frame: Frame, channels: Int, directions: Int, version: Int) {
        self.frame = frame; self.version = version
        size = frame.parts.count * channels; ways = frame.parts.count * directions
        measures = levels(size); measuresBefore = levels(size); evidence = levels(ways)
    }
    func keep() { if versionBefore != version { measuresBefore.update(from: measures, count: size); versionBefore = version } }
    deinit { measures.deallocate(); measuresBefore.deallocate(); evidence.deallocate() }
}
/// What of a body can't change any more. It is never changed itself: when more is settled there is another one.
final class Committed: Sendable {
    /// Without anything settled yet there are none of these.
    let measures: [Double], suppressed: [Bool], directions: [Int], joins: [(one: Int, other: Int)], version: Int
    init(measures: [Double] = [], suppressed: [Bool] = [], directions: [Int] = [], joins: [(one: Int, other: Int)] = [], version: Int) {
        self.measures = measures; self.suppressed = suppressed; self.directions = directions; self.joins = joins; self.version = version
    }
}

// ---- Who and what there is ----

/// What everybody and everything has.
class Entity {
    /// Which class it is, so that nobody has to ask the language for it each time.
    enum Sort: UInt8 { case creature, thing, place, caretaker, home, stranger }
    let id: EntityID, sort: Sort
    /// Components that nothing here works with yet, as they came in a save, and what this version has no words for.
    var kept: [String: JSON] = [:]
    init(_ id: EntityID, _ sort: Sort) { self.id = id; self.sort = sort }
}
/// What is hot of whoever and whatever can be reached by signals. It lives as long as its owner.
struct Row {
    var sort: Entity.Sort, kind: Def = none
    /// As they are, as they were when this step began, and as they come to be while a step is worked out. Not a number where there is no such state.
    var states: UnsafeMutablePointer<Double>, statesBefore: UnsafeMutablePointer<Double>, statesNext: UnsafeMutablePointer<Double>
    var traits: UnsafeMutablePointer<Double>, traitsBefore: UnsafeMutablePointer<Double>, traitsNext: UnsafeMutablePointer<Double>, shown: UnsafeMutablePointer<Double>
    /// By signal and then by source, the one order in which they are always gone through.
    var exposures = Heap<Exposure>(8)
    /// What has reached it by now, while exposures are only being worked out.
    var incoming = Heap<Exposure>(8)
    /// What each push of this step did to a creature, and what that has come to expect.
    var effects: Heap<PushEffect>, known: Known, familiar: Familiars
    /// The dimensions that could learn something from those.
    var teaches: Dimensions = 0
    /// By reading: what it came to, and for which body or which count of heads that was.
    var readings: UnsafeMutablePointer<Kept>
    struct Kept { var first = -1, second = -1, amount = 0.0 }

    init(_ sort: Entity.Sort, _ rules: Rules) {
        self.sort = sort
        // Only a creature feels what was done to it, and expects and knows anything.
        if sort == .creature { effects = Heap(64); known = Known(256); familiar = Familiars() } else { (effects, known, familiar) = Row.mindless }
        let many = rules.states.count, some = sort == .creature ? rules.traits.count : 1, genes = sort == .creature ? rules.genes.count : 1
        states = levels(many); statesBefore = levels(many); statesNext = levels(many)
        traits = levels(some); traitsBefore = levels(some); traitsNext = levels(some); shown = levels(genes)
        readings = .allocate(capacity: max(1, rules.readings.count))
        readings.initialize(repeating: Kept(), count: max(1, rules.readings.count))
    }
    /// What is gone has no levels any more, and only its kind is ever asked for. Thousands of butterflies come and go in a life.
    private(set) var isBare = false
    mutating func strip() {
        if isBare { return }
        free()
        (states, statesBefore, statesNext) = (Row.nothing, Row.nothing, Row.nothing)
        exposures = Heap(1); incoming = Heap(1)
        isBare = true
    }
    /// Levels of which none is there, for all that are bare. It is never written to.
    nonisolated(unsafe) private static let nothing = levels(4096)
    /// What all have in place of a mind who have none. It is never written to either.
    nonisolated(unsafe) private static let mindless = (Heap<PushEffect>(1), Known(1), Familiars())
    func free() {
        exposures.free(); incoming.free()
        if sort == .creature { effects.free(); known.free(); familiar.free() }
        if isBare { return }
        for room in [states, statesBefore, statesNext, traits, traitsBefore, traitsNext, shown] { room.deallocate() }
        readings.deallocate()
    }
}
/// Those that can be reached by signals and have levels.
class Receptive: Entity {
    let row: UnsafeMutablePointer<Row>
    /// The things it is inside of.
    var walls: [EntityID] = []
    init(_ id: EntityID, _ sort: Sort, _ rules: Rules) { row = .allocate(capacity: 1); row.initialize(to: Row(sort, rules)); super.init(id, sort) }
    deinit { row.pointee.free(); row.deinitialize(count: 1); row.deallocate() }

    var kind: Def { get { row.pointee.kind } set { row.pointee.kind = newValue } }
    var states: UnsafeMutablePointer<Double> { row.pointee.states }
    var exposures: UnsafeMutableBufferPointer<Exposure> { row.pointee.exposures.items }
}

final class Creature: Receptive {
    var at = Where.nowhere
    /// Whether Starting still has to give it all it begins with.
    var isNew = true
    var began: Int?, hatched: Int?, hatchedDay: Int?, hatchedBefore: Int?
    var genome: Genome?
    var core: Def = none, scaffolds: [(block: Def, from: GrownFrom)] = []
    var body: Body?, committed: Committed, committedBefore: Committed
    var committedTraits: [Double] = []
    /// The line it was founded of.
    var line: Def = none
    var key: String?, origin: String?, descent: JSON = .null, disputed: Bool?, isPet: Bool?, name: String?
    var death: DeathRecord?, near: Int?, nearSeen: Int?
    var intent: Intent?, doing: Activity?
    var first: [Experience] = [], shared: [Experience] = [], late = Lately()
    var relations: [Relation] = [], traces: [Trace] = []
    /// Of things and of somebody, each by id.
    var sightings: [Sighting] = [], seen: [Sighting] = []
    /// By event (`Rules.events`): how weary it is of it, and since when.
    var weary: [Double] = [], wearySince: [Int] = []
    /// By what they come after, and then by action.
    var customs: [Custom] = []
    var ailments: [Ailment] = []
    var growing: Growing?

    var phase: Phase { hatched == nil ? .egg : .hatched }
    var traits: UnsafeMutablePointer<Double> { row.pointee.traits }
    var effects: UnsafeMutableBufferPointer<PushEffect> { row.pointee.effects.items }
    func take(shown: [Double]) { for (g, level) in shown.enumerated() { row.pointee.shown[g] = level } }
    init(_ id: EntityID, _ rules: Rules) { committed = Committed(version: 0); committedBefore = committed; super.init(id, .creature, rules) }
}
final class Thing: Receptive {
    var at = Where.nowhere, gone: Int?
    init(_ id: EntityID, _ rules: Rules) { super.init(id, .thing, rules) }
}
final class Place: Receptive {
    /// What the kind of its home gives off in each of its places. Looked up once, because neither ever changes.
    var climate: (emitter: Def, emits: EmissionList)?
    var home = nobody, crowd: (hatched: Int?, eggs: Int?) = (nil, nil)
    /// Who and what is in it, kept until somebody moves.
    var creatures: [Creature] = [], things: [Thing] = []
    /// While exposures are being worked out: how strong each signal is here by now, and what everybody and everything here gets alike.
    let heard: UnsafeMutablePointer<Double>
    var toCreatures = Heap<Exposure>(16), toThings = Heap<Exposure>(16)
    init(_ id: EntityID, _ rules: Rules) { heard = levels(rules.signals.count); super.init(id, .place, rules) }
    deinit { heard.deallocate(); toCreatures.free(); toThings.free() }
}
final class Caretaker: Entity {
    var at = Where.nowhere, intent: Intent?, doing: Activity?, emergencies: [Activity] = []
    /// Since when they are there (`Presence`). Nothing while they aren't: then they are nowhere.
    var came: Int?
    init(_ id: EntityID) { super.init(id, .caretaker) }
}
final class Home: Entity {
    var kind: Def = none, policy: Def = none, key: String?
    init(_ id: EntityID) { super.init(id, .home) }
}
/// Whoever is of a class nothing here runs for, such as somebody from another world. All of it is kept as it came.
final class Stranger: Entity {
    let className: String
    /// Of whoever lives elsewhere, and of what a friend brought: what kind it is, the traits and visible states that were seen, and whether and on which day it was
    /// heard that they have died. Worked out from what is kept of them (Visits.swift).
    var kind: Def = Living.none, levels: [Def: Double] = [:], passed: Int?, passedDay: Int?
    init(_ id: EntityID, _ name: String) { className = name; super.init(id, .stranger) }
}

/// What somebody lived or watched lately, in the order it was noted.
struct Lately {
    private(set) var line = Line<Experience>()
    private var bySerial: [EntityID: Experience] = [:], watched: [EntityID] = []
    subscript(_ serial: EntityID) -> Experience? { bySerial[serial] }
    mutating func add(_ one: Experience) { line.append(one); bySerial[one.serial] = one; if !one.lived { watched.append(one.serial) } }
    mutating func drop(before oldest: Double) { for one in line.drop(oldest, { Double($0.start) }) { bySerial[one.serial] = nil } }
    /// It is noticed again after a while, and goes on. So it stands where it did by its age.
    mutating func takeUp(_ one: Experience) { line.insert(one) { $0.start > one.start }; bySerial[one.serial] = one; if !one.lived { watched.append(one.serial) } }
    /// Takes out what was only watched and nobody will ask for again.
    mutating func dropWatched(_ isDone: (Experience) -> Bool) {
        if watched.isEmpty { return }
        var gone = Set<EntityID>()
        watched.removeAll { serial in guard let one = bySerial[serial] else { return true }; if isDone(one) { gone.insert(serial); return true }; return false }
        if gone.isEmpty { return }
        line.remove { gone.contains($0.serial) }; for one in gone { bySerial[one] = nil }
    }
}

/// Records that stand about in the order of their age, and go as they get too old.
struct Line<One> {
    private(set) var all: [One] = []
    private var start = 0
    var items: ArraySlice<One> { all[start...] }
    var isEmpty: Bool { start == all.count }
    mutating func append(_ one: One) { all.append(one) }
    mutating func insert(_ one: One, before: (One) -> Bool) { all.insert(one, at: all[start...].firstIndex(where: before) ?? all.count) }
    mutating func remove(_ which: (One) -> Bool) { all.removeFirst(start); start = 0; all.removeAll(where: which) }
    /// Takes out what is from before `oldest`. What was only noted a little later than it happened is still found.
    @discardableResult mutating func drop(_ oldest: Double, _ since: (One) -> Double) -> [One] {
        var last = start, found = 0
        for i in start..<all.count {
            let second = since(all[i])
            if second < oldest { found += 1; last = i + 1 } else if second > oldest + 7200 { break }
        }
        guard found > 0 else { return [] }
        let gone = all[start..<last].filter { since($0) < oldest }, stays = all[start..<last].filter { since($0) >= oldest }
        start = last - stays.count
        for (i, one) in stays.enumerated() { all[start + i] = one }
        if start > 64 && start * 2 > all.count { all.removeFirst(start); start = 0 }
        return gone
    }
}

/// What somebody has come to expect, by what tells one impression from another.
struct Impression {
    var cue: Cue, dimension: Int, lived: Bool, asPartner: Bool, sign: Def, signer: EntityID
    var goodFading = 0.0, goodLasting = 0.0, badFading = 0.0, badLasting = 0.0, last = 0
    /// Python's order of keys: cue, dimension, how ("Lived" before "Watched"), as partner, sign and signer.
    func isBefore(_ o: Impression) -> Bool {
        (cue, dimension, lived ? 0 : 1, asPartner ? 1 : 0, sign, signer) < (o.cue, o.dimension, o.lived ? 0 : 1, o.asPartner ? 1 : 0, o.sign, o.signer)
    }
}
struct Known {
    private(set) var all: Heap<Impression>
    private var plain = Table()
    /// Those of answers to a sign, which are few, by their places in `all`.
    private var answers = Heap<Int>(4)
    /// How many there were when they were last looked through for what is too much.
    var looked = -1
    init(_ room: Int) { all = Heap(room) }

    @inline(__always) static func key(_ cue: Cue, _ dimension: Int, _ lived: Bool, _ asPartner: Bool) -> UInt64 {
        UInt64(cue) << 8 | UInt64(dimension) << 2 | (lived ? 0 : 2) | (asPartner ? 1 : 0)
    }
    @inline(__always) func find(_ cue: Cue, _ dimension: Int, _ lived: Bool, _ asPartner: Bool) -> Int { plain[Known.key(cue, dimension, lived, asPartner)] }
    func find(_ cue: Cue, _ dimension: Int, _ lived: Bool, _ asPartner: Bool, _ sign: Def, _ signer: EntityID) -> Int {
        if sign == none && signer == nobody { return find(cue, dimension, lived, asPartner) }
        for at in answers.items { let one = all[at]; if one.cue == cue && one.dimension == dimension && one.lived == lived && one.asPartner == asPartner && one.sign == sign && one.signer == signer { return at } }
        return none
    }
    func put(_ one: Impression, at place: Int) { all[place] = one }
    mutating func add(_ one: Impression) {
        if one.sign == none && one.signer == nobody { plain[Known.key(one.cue, one.dimension, one.lived, one.asPartner)] = all.count } else { answers.append(all.count) }
        all.append(one)
    }
    /// Forgets one. The last one takes its place, so whoever forgets several begins with the last.
    mutating func forget(_ at: Int) {
        func isPlain(_ one: Impression) -> Bool { one.sign == none && one.signer == nobody }
        func key(_ one: Impression) -> UInt64 { Known.key(one.cue, one.dimension, one.lived, one.asPartner) }
        let gone = all[at], last = all.count - 1, moved = all[last]
        if isPlain(gone) { plain.remove(key(gone)) } else { answers.swapOut(answers.items.firstIndex(of: at)!) }
        if at != last { if isPlain(moved) { plain[key(moved)] = at } else { answers[answers.items.firstIndex(of: last)!] = at } }
        all.swapOut(at)
    }
    func free() { all.free(); answers.free(); plain.free() }
}

/// How well somebody knows whoever and whatever they have to do with, by what that is (section 9, Knowing).
struct Familiars {
    struct One { var cue: Cue, known: Double, last: Int }
    private(set) var all: Heap<One>
    private var places = Table()
    init() { all = Heap(4) }
    @inline(__always) func find(_ cue: Cue) -> Int { places[UInt64(cue)] }
    mutating func put(_ one: One) {
        let at = find(one.cue)
        if at != none { all[at] = one } else { places[UInt64(one.cue)] = all.count; all.append(one) }
    }
    /// The last one takes its place, so whoever forgets several begins with the last.
    mutating func forget(_ at: Int) {
        let last = all.count - 1, moved = all[last]
        places.remove(UInt64(all[at].cue))
        if at != last { places[UInt64(moved.cue)] = at }
        all.swapOut(at)
    }
    func free() { all.free(); places.free() }
}

// ---- The world ----

final class World {
    let rules: Rules
    // Origin, Branch and Clock.
    var seed = 0, createdAt = 0, worldKey = "", secret = "", rulesVersion = 1
    var branch = "", run = ""
    var now: Int?, offset = 0, nextSerial = 1
    var inputs: [Input] = [], refusesBefore: Int?
    var passages: [Passage] = [] { didSet { waysFrom = [:] } }
    /// Where one can get to from each place, and in how many seconds. Kept until a passage opens or shuts.
    var waysFrom: [EntityID: [(place: EntityID, seconds: Int)]] = [:]
    /// Which ways that come and go are there, in the order of `Rules.tides`, and for when that was looked at.
    var tides: (second: Int, offset: Int, there: [Bool]) = (.min, 0, [])
    var underWay: [UnderWay] = [], afterEffects: [AfterEffect] = []
    var calendar: [Occasion: Int] = [:]
    /// Who the rivals were in each contest that anything still speaks of.
    private(set) var contests: [[EntityID]] = []
    var occurrences = Line<Occurrence>()
    /// By their keys, and what of them is played right now (Visits.swift).
    var visits: [Visit] = [], playing: Playing?
    /// The world's own components that nothing here works with yet.
    var kept: [String: JSON] = [:]

    private(set) var creatures: [Creature] = [], things: [Thing] = [], places: [Place] = [], caretakers: [Caretaker] = [], homes: [Home] = [], strangers: [Stranger] = []
    /// Those that nothing sets aside: no dead creature, and nothing that is gone.
    private(set) var living: [Creature] = [], there: [Thing] = []
    /// By id where somebody is in `byPlace`, and their rows by that. It is behind a pointer because nearly everything asks for it, and Swift looks at
    /// each access to a variable of a class whether somebody else is just changing it.
    private struct Index { var table = Table(), rows = Heap<UnsafeMutablePointer<Row>?>(64), moves = 0 }
    private let index: UnsafeMutablePointer<Index>
    private var byPlace: [Entity] = []
    /// Room to draw in.
    let draw = Draw()

    /// Another number whenever anybody moves, hatches, dies or comes. What was found by counting heads holds until then.
    var moves: Int { index.pointee.moves }
    /// Who and what was set aside since exposures were last worked out.
    var left: Set<EntityID> = []
    private var versions = 0
    /// How strong each cycle is right now, and since which move everybody is where the places say.
    let cycles: UnsafeMutablePointer<Double>
    var movesSeen = -1
    /// Another number whenever there is a new day to remember for anybody: somebody came, hatched, met somebody or died.
    var memories = 0
    /// The day, and the number of memories, for which every birthday and holiday is settled.
    var settledDays: (today: Int, memories: Int) = (.min, 0)
    /// Waiting inputs, and from when on there is one to forget. Nothing while that has to be looked up again.
    var waiting: (seconds: [Int], forgets: Int)?
    /// Occasions by what they fell on, for one day.
    var occasions = OccasionNotes()

    init(_ rules: Rules) { self.rules = rules; cycles = levels(rules.signals.count); index = .allocate(capacity: 1); index.initialize(to: Index()) }
    deinit { cycles.deallocate(); index.pointee.table.free(); index.pointee.rows.free(); index.deallocate() }

    func version() -> Int { versions += 1; return versions }
    func serial() -> EntityID { nextSerial += 1; return nextSerial - 1 }

    // ---- Who is there ----

    @inline(__always) func find(_ id: EntityID) -> Entity? { let at = index.pointee.table[UInt64(id)]; return at < 0 ? nil : byPlace[at] }
    /// The row of whoever or whatever can be reached by signals. Asking for it costs least.
    @inline(__always) func row(_ id: EntityID) -> UnsafeMutablePointer<Row>? { let at = index.pointee.table[UInt64(id)]; return at < 0 ? nil : index.pointee.rows[at] }
    func creature(_ id: EntityID) -> Creature? { find(id).flatMap { $0.sort == .creature ? unsafeDowncast($0, to: Creature.self) : nil } }
    func thing(_ id: EntityID) -> Thing? { find(id).flatMap { $0.sort == .thing ? unsafeDowncast($0, to: Thing.self) : nil } }
    func place(_ id: EntityID) -> Place? { find(id).flatMap { $0.sort == .place ? unsafeDowncast($0, to: Place.self) : nil } }
    func caretaker(_ id: EntityID) -> Caretaker? { find(id).flatMap { $0.sort == .caretaker ? unsafeDowncast($0, to: Caretaker.self) : nil } }
    func isCaretaker(_ id: EntityID) -> Bool { find(id)?.sort == .caretaker }
    /// Whoever and whatever signals can reach.
    func receptive(_ id: EntityID) -> Receptive? { find(id).flatMap { $0.sort.rawValue <= Entity.Sort.place.rawValue ? unsafeDowncast($0, to: Receptive.self) : nil } }

    func add(_ one: Entity) {
        index.pointee.table[UInt64(one.id)] = byPlace.count
        byPlace.append(one)
        if one.sort != .thing { memories += 1 }
        index.pointee.rows.append((one as? Receptive)?.row)
        switch one {
        case let c as Creature: creatures.append(c); if c.death == nil { living.append(c) }
        case let t as Thing: things.append(t); if t.gone == nil { there.append(t) }
        case let p as Place: places.append(p); waysFrom = [:]
        case let c as Caretaker: caretakers.append(c)
        case let h as Home: homes.append(h)
        case let s as Stranger: strangers.append(s)
        default: break
        }
        recount()
    }
    /// Somebody who was turned away as they came, and never lived here. Their id isn't given again.
    func forget(_ c: Creature) { index.pointee.table[UInt64(c.id)] = -1; creatures.removeAll { $0 === c }; living.removeAll { $0 === c }; recount() }
    /// What counts heads has to look again.
    func recount() { index.pointee.moves += 1 }
    func setAside(_ c: Creature, _ death: DeathRecord) { memories += 1; c.death = death; living.removeAll { $0 === c }; left.insert(c.id); recount() }
    func setAside(_ t: Thing, _ second: Int) {
        if t.gone == nil { there.removeAll { $0 === t } }
        t.gone = second; left.insert(t.id); recount()
    }

    // ---- Contests ----

    /// Keeps who the rivals were, and gives their place.
    func contest(_ rivals: [EntityID]) -> Int { contests.append(rivals); return contests.count - 1 }
    func rivals(_ roles: Roles) -> [EntityID] { roles.rivals == none ? [] : contests[roles.rivals] }
    /// Whether something is done with somebody, as the Other or as a rival.
    func isWith(_ roles: Roles, _ who: EntityID) -> Bool { roles.other == who || (roles.rivals != none && contests[roles.rivals].contains(who)) }

    // ---- Where ----

    func whereabouts(_ id: EntityID) -> Where {
        guard let one = find(id) else { return .nowhere }
        switch one.sort {
        case .creature: return unsafeDowncast(one, to: Creature.self).at
        case .thing: return unsafeDowncast(one, to: Thing.self).at
        case .caretaker: return unsafeDowncast(one, to: Caretaker.self).at
        default: return .nowhere
        }
    }
    func put(_ id: EntityID, _ at: Where) {
        switch find(id) { case let c as Creature: c.at = at; case let t as Thing: t.at = at; case let c as Caretaker: c.at = at; default: return }
        recount()
    }
    /// The place somebody or something is in, also inside a thing or held by somebody. Only what is gone is nowhere.
    func place(of at: Where) -> EntityID {
        var at = at
        while true {
            switch at {
            case .nowhere: return nobody
            case .inPlace(let p): return p
            case .inside(let t): at = whereabouts(t)
            case .heldBy(let h): at = whereabouts(h)
            }
        }
    }
    func place(of id: EntityID) -> EntityID { place(of: whereabouts(id)) }
    /// The hour of the day by local time.
    func hourOfDay(_ second: Int) -> Int { let at = createdAt + offset + second; return (at - floorDivide(at, 86_400) * 86_400) / 3600 }
    /// The things somebody or something is inside of, from the innermost out. Whatever is held is where its holder is.
    func containers(_ id: EntityID) -> [EntityID] {
        var found: [EntityID] = [], at = whereabouts(id)
        while true {
            switch at {
            case .nowhere, .inPlace: return found
            case .inside(let t): found.append(t); at = whereabouts(t)
            case .heldBy(let h): at = whereabouts(h)
            }
        }
    }
}

/// What a date or an anniversary last fell on, for as long as it is the same day.
struct OccasionNotes {
    var today = Int.min
    var dates: [Int?] = []
    var months: [Int: Int?] = [:]
}
