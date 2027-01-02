// simulation/rules.py, its first half: what the definitions ask, made ready once. No state, action, thing or place is named here.
//
// Python makes a function of every test and factor. Here they are rows of flat tables, and a list of them is a range of rows (Memory.swift). So
// asking one costs nothing but the looking.

typealias TestList = Range<Int>
typealias FactorList = Range<Int>
typealias EmissionList = Range<Int>
typealias MakingList = Range<Int>
typealias PullList = Range<Int>
/// Dimensions as bits, by their place among the dimensions. Going through the bits upward is going through their names in order.
typealias Dimensions = UInt64

enum Sort: UInt8 { case gene, signal, state, trait, reading, channel, direction }
struct Quantity { var sort: Sort, at: Int }

enum Role: String { case itself = "Self", doer = "Doer", other = "Other", thing = "Thing", tool = "Tool", place = "Place", partner = "Partner", action = "Action", answer = "Answer" }
extension Role {
    static let inOrder: [Role] = [.itself, .doer, .other, .thing, .tool, .place, .partner, .action, .answer]
    var number: UInt64 { UInt64(Role.inOrder.firstIndex(of: self)!) }
}
/// Up to fifteen roles in the order in which they were written. That order counts, because it is the one in which numbers are multiplied.
struct RoleList: Sequence, IteratorProtocol {
    private var rest: UInt64 = 0
    init(_ roles: [Role]) { for role in roles.reversed() { rest = rest << 4 | (role.number + 1) } }
    init(_ names: JSON) { self.init(names.texts.compactMap(Role.init)) }
    @inline(__always) var isEmpty: Bool { rest == 0 }
    @inline(__always) mutating func next() -> Place? {
        if rest == 0 { return nil }
        defer { rest >>= 4 }
        return Place(rawValue: UInt8(rest & 15) - 1)
    }
    /// A role by its number. The names are only needed while rules are read.
    enum Place: UInt8 { case itself, doer, other, thing, tool, place, partner, action, answer }
    func contains(_ one: Place) -> Bool { for p in self where p == one { return true }; return false }
}

enum Receiver: String {
    case doer = "Doer", other = "Other", thing = "Thing", tool = "Tool", place = "Place", bystanders = "Bystanders", best = "Best", rest = "Rest"
    case everyone = "Everyone", things = "Things", places = "Places", inside = "Inside", holder = "Holder", around = "Around", next = "Next"
}
enum Phase: Int { case egg, hatched }
enum During: String {
    case egg = "Egg", hatched = "Hatched", both = "Both"
    func holds(_ p: Phase) -> Bool { self == .both || (self == .egg) == (p == .egg) }
    var phases: [Phase] { self == .both ? [.egg, .hatched] : self == .egg ? [.egg] : [.hatched] }
}
enum Since: String { case beginning = "Beginning", hatching = "Hatching" }

struct Test {
    enum Kind: UInt8 { case quantity, stage, lastDays, expects, circumstance, anyOf, noneOf }
    var kind: Kind
    var quantity = Quantity(sort: .state, at: 0)
    /// `of` a role, and `about` whom. Not about anybody is `.itself`.
    var of = RoleList.Place.itself, about = RoleList.Place.itself
    /// At least, below, and at most. Without one it is without an end.
    var low = -Double.infinity, high = Double.infinity, most = Double.infinity, hasMost = false
    var starts = 0, ends = Int.max, since = Since.hatching
    var dimension = 0, firsthand = false, wanted = false
    var list: TestList = 0..<0
    /// The stage or the circumstance, for whoever has to say why.
    var def: Def = none
}

struct Factor {
    enum Kind: UInt8 { case quantity, expects, howWell, newness }
    var kind: Kind
    var quantity = Quantity(sort: .state, at: 0)
    var of = RoleList.Place.itself, about = RoleList.Place.itself
    var curve = Curve.linear, inverted = false
    var dimension = 0, firsthand = false, side = 1.0, otherwise = 0.0
}

/// Something asked of one part of a body.
struct PartTest {
    enum Kind: UInt8 { case measure, direction, region, itself }
    var kind: Kind, at = 0, low = -Double.infinity, high = Double.infinity, wanted = false
}

/// One InfluenceDefinition, ready to be asked how hard it pushes.
struct Influence {
    var name: Def, cause: Quantity, effect: Int, during: During, rate: Double, curve: Curve
    var tests: TestList, factors: FactorList, dimensions: Dimensions, asks: Bool, parts: Range<Int>
}

/// The influences on one sort of thing: those that go by a signal, by that signal, and the others. Each list is in the order of their names, and
/// that is the order in which pushes are added up: first these others, then exposure by exposure.
struct Plan {
    /// By phase.
    var steady: (Range<Int>, Range<Int>) = (0..<0, 0..<0)
    /// By phase and signal: where in the rows of influences each list is.
    var bySignal: Fixed<Range<Int>>, signals: Int
    @inline(__always) func steady(_ p: Phase) -> Range<Int> { p == .egg ? steady.0 : steady.1 }
    @inline(__always) func by(_ signal: Int, _ p: Phase) -> Range<Int> { bySignal[p.rawValue * signals + signal] }
}

/// `after`: for how many seconds it goes on after a successful end, or -1 if it is given while that is done.
struct Emission { var signal: Int, level: Double, to: Receiver, after: Int, tests: TestList, factors: FactorList, dimensions: Dimensions }
struct Making { var atStart: Bool, toDoer: Bool, howMany: Int, kind: Def, usesUp: RoleList }

struct Dimension {
    var def: Def, state: Int, good: Double, credits: RoleList, half: Double, fades: Double, kindShare: Double
    /// A window, or -1.
    var lasting: Double, window: Int, watching: Double, scaled: FactorList, watched: FactorList, creditsAnswer: Bool
    /// What is credited only later, to the traces of a signal, or of answers when that is -1.
    /// inVain: what speaks against an answer that nothing came of.
    struct Delay { var signal: Int, hours: Double, scaled: FactorList, creditHalf: Double, uneventful: Double, inVain: Double }
    var delay: Delay?
}

enum Describes: String { case creature = "Creature", thing = "Thing", place = "Place" }
/// How one state goes back to rest by itself.
struct StateRule { var def: Def, rest: Double, half: Double, visible: Bool, describes: Describes, during: During, onlyIfNamed: Bool, starting: Double }
/// What is left after so many seconds of how far a state was from rest, and how far a push of 1 a second gets in them.
struct Pace { var left: Double, each: Double }
struct TraitRule { var def: Def, rest: Double, half: Double, window: Int, starting: Double, isCharacter: Bool }
enum Opening: String { case constant = "Constant", falling = "Falling", peaked = "Peaked" }
struct Window { var opens: Double; var closes: Double?; var since: Since; var locks: Bool; var left: Double; var curve: Opening }
struct Channel { var def: Def; var window: Int; var half: Double; var starting: Double; var goesRound: Bool; var joinsAt: Double? }
struct Direction { var def: Def, window: Int, counts: Double }
struct Allocation { var uses: Range<Int>; var among: Int?; var further: Double }
struct Use { var channel: Int, takes: Double }
struct Gene { var def: Def, expression: String, alone: Bool, added: Bool }

enum Tie: String { case known = "Known", apart = "Apart", partners = "Partners", awaited = "Awaited", walkedOn = "WalkedOn" }
enum Gathers: String { case sum = "Sum", largest = "Largest", count = "Count", longest = "Longest" }
enum Within: String { case place = "Place", home = "Home", thing = "Thing" }
struct Counted: OptionSet {
    let rawValue: Int
    static let hatched = Counted(rawValue: 1), eggs = Counted(rawValue: 2), things = Counted(rawValue: 4), places = Counted(rawValue: 8), reserved = Counted(rawValue: 16), guests = Counted(rawValue: 32)
    static let names: [String: Counted] = ["Hatched": .hatched, "Eggs": .eggs, "Things": .things, "Places": .places, "Reserved": .reserved, "Guests": .guests]
}
struct Reading {
    enum Made {
        case between(Tie, caredFor: Int, eases: Double)
        case age(Since)
        case ratio(portion: Quantity, over: Quantity, whenNone: Double)
        case body(Gathers, multiplies: Range<Int>, parts: Range<Int>)
        case heads(Within, Counted, affords: UInt64)
    }
    var def: Def, fullAt: Double, made: Made, scaled: FactorList
}

struct Pull { var weight: Double, factors: FactorList }

struct Hope { var seeks: Int, from: RoleList }
struct Others: OptionSet {
    let rawValue: Int
    static let egg = Others(rawValue: 1), hatched = Others(rawValue: 2), caretaker = Others(rawValue: 4), guest = Others(rawValue: 8)
    static let names: [String: Others] = ["Egg": .egg, "Hatched": .hatched, "Caretaker": .caretaker, "Guest": .guest]
}
enum Moves: String {
    case nothing, thingToDoer = "ThingToDoer", thingToOther = "ThingToOther", thingIntoTool = "ThingIntoTool", thingToPlace = "ThingToPlace", doerIntoThing = "DoerIntoThing", doerToPlace = "DoerToPlace", doerToOther = "DoerToOther"
}
enum BondChange { case none, begins, ends }
/// What a hand does with a thing when somebody moves it (section 8, By hand).
enum HandMove { case none, laysDown, takesAway }

struct Action {
    struct Contest { var luck: Double, mostRivals: Int, scaled: FactorList }
    var def: Def, at: Int, byCreature: Bool, during: During, shortest: Int, longest: Int, involves: RoleList, otherIs: Others
    var needs: UInt64; var toolNeeds: UInt64; var placeNeeds: UInt64; var leavesOpen: Double?
    var onlyWhen: TestList, endsWhen: TestList, declinedWhen: TestList, exclusive: Bool, occupiesOther: Bool
    var moves: Moves, movesAtStart: Bool, makes: MakingList, staysInside: Bool, emits: EmissionList
    var effort: Double, effortScaled: FactorList, durationScaled: FactorList, dulls: Double, emergency: Bool
    var appeal: PullList; var hopes: Range<Int>; var bond: BondChange; var notWithin: Int; var contest: Contest?
    /// For how many seconds it can be answered, or -1 if it is no sign.
    var answered: Int
    /// For how many seconds something that follows can be what came of an answer to it, or -1 if it is as with any other sign.
    var paysOff: Int
    var byHand: HandMove, breedsCustoms: Bool
    var takesOther: Bool, takesThing: Bool, takesTool: Bool, takesPlace: Bool, goesToOther: Bool
    /// Whether it reaches its Other from wherever its doer is, as a call does; the sign that it is there to answer, if that is all it is for; and whether it takes its doer to another home.
    var fromAfar: Bool, answers: Def, leavesHome: Bool
    /// Whether it hopes for something of a place. Then its own is as good as any.
    var hopesForPlace: Bool

    init(_ r: Rules.Making, def: Def, at: Int) {
        let e = r.book[def], roles = e["involves"].texts.compactMap(Role.init)
        self.def = def; self.at = at
        byCreature = e["performedBy"].text == "Creature"; during = r.during(e["during"])
        shortest = e["shortestSeconds"].int ?? 1; longest = e["longestSeconds"].int ?? 1
        involves = RoleList(roles); otherIs = e["otherIs"].texts.reduce([]) { $0.union(Others.names[$1] ?? []) }
        needs = r.affordances(e["needsAffordance"]); toolNeeds = r.affordances(e["toolNeedsAffordance"]); placeNeeds = r.affordances(e["placeNeedsAffordance"])
        leavesOpen = e["leavesOpen"].number
        onlyWhen = r.tests(e["onlyWhen"]); endsWhen = r.tests(e["endsWhen"]); declinedWhen = r.tests(e["declinedWhen"])
        exclusive = e["exclusive"].flag ?? true; occupiesOther = e["occupiesOther"].flag ?? false
        moves = e["moves"].isNull ? .nothing : Moves(rawValue: e["moves"]["what"].text ?? "") ?? { r.wrong("nothing moves like \(e["moves"]["what"])"); return .nothing }()
        movesAtStart = e["moves"]["at"].text == "Start"
        makes = r.makings(e["makes"]); staysInside = e["staysInside"].flag ?? false; emits = r.emissions(e["emits"])
        effort = e["effort"].number ?? 0; effortScaled = r.factors(e["effortScaledBy"]); durationScaled = r.factors(e["durationScaledBy"])
        dulls = e["dullsNoticing"].number ?? 0; emergency = e["emergency"].flag ?? false
        appeal = r.pulls(e["appeal"]); hopes = r.hopes(e["hopes"])
        answered = e["answeredWithinSeconds"].int ?? -1; paysOff = e["paysOffWithinSeconds"].int ?? -1; bond = e["bond"].isNull ? .none : e["bond"].text == "Begins" ? .begins : .ends; notWithin = e["notWithin"].int ?? 0
        contest = e["contest"].isNull ? nil : Contest(luck: e["contest"]["luck"].number ?? 0, mostRivals: e["contest"]["mostRivals"].int ?? 0, scaled: r.factors(e["contest"]["scaledBy"]))
        takesOther = roles.contains(.other); takesThing = roles.contains(.thing); takesTool = roles.contains(.tool); takesPlace = roles.contains(.place)
        goesToOther = moves == .doerToOther; fromAfar = e["fromAfar"].flag ?? false; answers = e["answers"].isNull ? none : r.def(e["answers"]); leavesHome = e["leavesHome"].flag ?? false
        byHand = e["byHand"].isNull ? .none : e["byHand"].text == "LaysDown" ? .laysDown : .takesAway; breedsCustoms = e["breedsCustoms"].flag ?? false
        hopesForPlace = e["hopes"].list.contains { $0["from"].texts.contains("Place") }
    }
}

/// A kind of thing or place, and what can change by itself in those of it, so that nobody has to look at what can't.
struct Kind {
    var def: Def, emits: EmissionList, starts: Range<Int>, goneWhen: TestList, letsThrough: FactorList, offers: UInt64, givesAround: Bool
    var drifts = false, goneByItself = false
}
struct Start { var state: Int, level: Double }

struct Happening {
    enum Comes { case byChance, date(month: Int, day: Int), onHatching(months: Int), onMeeting(months: Int), onLosing(months: Int) }
    var def: Def, emits: EmissionList, makes: MakingList, onlyWhen: TestList, shortest: Int, longest: Int, everywhere: Bool
    /// The chance at each look, or not a number if it comes otherwise.
    var chance: Double, comes: Comes
    var breedsCustoms: Bool
    init(_ r: Rules.Making, def: Def, every: Int) {
        let e = r.book[def], on = e["comesOn"], months = on["everyMonths"].int ?? 12
        breedsCustoms = r.book[def]["breedsCustoms"].flag ?? false; self.def = def; emits = r.emissions(e["emits"]); makes = r.makings(e["makes"]); onlyWhen = r.tests(e["onlyWhen"])
        shortest = e["shortestSeconds"].int ?? 1; longest = e["longestSeconds"].int ?? 1; everywhere = e["reaches"].text == "World"
        // The logarithm to the base of 2 of the chance that it doesn't happen, for as long as until the next look.
        chance = e["chancePerHour"].number.map { p in 1.0 - exp2((p >= 1.0 ? -2000.0 : ln(1.0 - p) / ln2) * Double(every) / Double(hour)) } ?? .nan
        if let parts = on["onDate"].text?.split(separator: "-").compactMap({ Int($0) }), parts.count == 2 { comes = .date(month: parts[0], day: parts[1]); return }
        switch on["dayOf"].text {
        case "Hatched": comes = .onHatching(months: months)
        case "Met": comes = .onMeeting(months: months)
        case "Lost": comes = .onLosing(months: months)
        case nil: comes = .byChance
        default: r.wrong("nobody remembers the day of \(on["dayOf"])"); comes = .byChance
        }
    }
}

struct Illness { var def: Def; var during: During; var sets: TestList; var clears: TestList; var emits: EmissionList; var fatalAfter: Double?; var rescue: Double; var relief: Set<Def>; var withheld: Set<Def>; var signs: [Def] }
struct OldAge { var def: Def, full: Double, goodbye: Double, near: Double, longer: PullList, onlyWhen: TestList, signs: [Def] }
struct Temper {
    var boredom: Pull, caution: Pull, curiosity: Pull, noise: Pull, step: Double, halfLifeHours: Double
    /// How fast it gets to know something and has forgotten it again, and what it has of seeing it with others, or of knowing another of its kind.
    var halfKnownHours: Double, newAgainDays: Double, watchedShare: Double, kindsShare: Double
    /// How it gets used to the hour at which somebody comes, and when it doesn't wait for them.
    var visitDays: Double, visitStep: Double, comingLasts: Int, walkingOnLasts: Int, contentHours: Double
    /// How much a custom pulls, how fast one comes and goes, and for how many seconds what it does is still done after something.
    var custom: Pull, customStep: Double, customWithin: Int
}
struct Species { var def: Def; var temper: Temper?; var travel: FactorList; var hatches: TestList; var core: Def; var mostParts: Int; var startsWith: [(state: Int, level: Double)]; var oldAge: OldAge?
    /// For how many seconds an egg had lain somewhere when it gets here: found, or from a friend.
    var lain: Int
}
/// everyHours: a period of its own, as the sea has. Not a number for what goes by the day or the year.
struct Cycle { var def: Def, signal: Int, yearly: Bool, peak: Double, everyHours: Double }
struct Stage { var def: Def, since: Since, starts: Int, ends: Int }
extension Rules {
    /// From which age and until which one nobody's stage changes.
    func stays(_ since: Since, _ age: Int) -> (from: Int, until: Int) {
        var from = Int.min, until = Int.max
        for one in stages where one.since == since { for edge in [one.starts, one.ends] { if edge <= age { from = max(from, edge) } else { until = min(until, edge) } } }
        return (from, until)
    }
}
/// emits: its climate. callsUp: what whoever plays can ask for only there, or none. eggLiesIn: in which kind of its places somebody can find an egg, or none.
struct HomeRule { var def: Def, most: Int, opens: [Def], passages: [(kind: Def, one: Def, other: Def)], policy: Def, emits: EmissionList, callsUp: Def, eggLiesIn: Def }
/// onlyWhen: whether there is such a way at all just now.
struct PassageRule { var open: Double, seconds: Int, onlyWhen: TestList }
/// A family of founders that is only found in one kind of home.
struct FounderLine { var def: Def, species: Def, home: Def }

/// What the way of having young with somebody from elsewhere asks of ours: that they have done one of these together on this very visit, what it thinks of the other one, and what else holds of it.
struct PairingRule { var def: Def, play: Set<Def>, liking: TestList, also: TestList }

/// The numbers of every world.
struct WorldRules {
    let stepSeconds: Int, chanceEvery: Int, absence: Double, inputsKept: Double, occurrencesKept: Double, experiencesKept: Double
    let firstKept: Int, sharedKept: Int, impressionsKept: Int, sightingsKept: Int, acquaintancesKept: Int, bondsKept: Double, partners: Int, retry: Int, settles: Int, travel: Int
    /// How long anything lasts at most that two do on a visit, and for how long neither wants anything of the other by itself after it.
    let longestOnVisit: Int, restsOnVisit: Int
    init(_ e: JSON) throws {
        func whole(_ n: String) throws -> Int { guard let x = e[n].int else { throw Unreadable("the rules of every world lack \(n)") }; return x }
        func number(_ n: String) throws -> Double { guard let x = e[n].number else { throw Unreadable("the rules of every world lack \(n)") }; return x }
        stepSeconds = try whole("longestStepSeconds"); chanceEvery = try whole("happeningChanceEverySeconds"); absence = try number("longestTrustedAbsence")
        inputsKept = try number("inputsKeptHours"); occurrencesKept = try number("occurrencesKeptHours"); experiencesKept = try number("experiencesKeptHours")
        firstKept = try whole("firstExperiencesKept"); sharedKept = try whole("sharedExperiencesKept"); impressionsKept = try whole("impressionsKept")
        sightingsKept = try whole("sightingsKept"); acquaintancesKept = try whole("acquaintancesKept"); bondsKept = try number("bondsKeptDays"); partners = try whole("partnersAtOnce")
        retry = try whole("retryAfterSeconds"); settles = try whole("intentSettlesAfterSeconds"); travel = try whole("travelSeconds")
        longestOnVisit = try whole("longestOnVisitSeconds"); restsOnVisit = try whole("restsOnVisitSeconds")
    }
}

/// An age that isn't a whole number of seconds counts as the nearest that is.
func secondsIn(_ days: Double) -> Int { floored(days * Double(day) + 0.5) }

/// A book with everything in it that is asked again and again made ready.
public final class Rules: @unchecked Sendable {
    public let book: Book
    let world: WorldRules
    // Rows that lists of other rows point into.
    let tests: Fixed<Test>, factors: Fixed<Factor>, partTests: Fixed<PartTest>, emissions: Fixed<Emission>, makings: Fixed<Living.Making>, pulls: Fixed<Pull>, hopes: Fixed<Hope>, starts: Fixed<Start>, uses: Fixed<Use>, numbers: Fixed<Int>
    let influences: Fixed<Influence>

    let states: Fixed<StateRule>, traits: Fixed<TraitRule>, genes: [Gene], readings: Fixed<Reading>, channels: Fixed<Channel>, directions: Fixed<Direction>
    /// By state and the seconds of a step.
    private let paces: Fixed<Pace>, paceWidth: Int
    @inline(__always) func pace(_ state: Int, _ seconds: Int) -> Pace { paces[state * paceWidth + seconds] }
    /// By direction: the channels it favors.
    let favors: [Set<Int>]
    /// The name of each, by its place.
    let signals: [Def]
    let dimensions: Fixed<Dimension>, drives: [(during: During, seeks: Int, factors: FactorList)]
    /// Those dimensions that learn from a state.
    let learnFrom: Fixed<Dimensions>
    /// By signal: for how many hours apart an hour of it makes up, or nothing.
    let company: Fixed<Double>
    let windows: Fixed<Window>, stages: [Stage]
    let onStates: Plan, onThings: Plan, onPlaces: Plan, onTraits: Plan, onParts: Plan

    let actions: Fixed<Action>, ofCreatures: [Int], longestSign: Int
    /// What a caretaker does who does nothing with anybody, if there is such a thing.
    let looksOn: Def?
    /// By action and signal: whether that only comes of what the action leaves behind, and not of doing it.
    private let afterwards: Fixed<Bool>
    func comesAfterwards(_ action: Int, _ signal: Int) -> Bool { afterwards[action * signals.count + signal] }
    let happenings: Fixed<Happening>, illnesses: [Illness], cycles: [Cycle], allocations: Fixed<Allocation>
    /// By a definition: its place among the actions, happenings, illnesses, kinds of things and places, or species, and -1 for any other.
    private let placeOf: Fixed<(action: Int, happening: Int, illness: Int, kind: Int, species: Int)>
    let kinds: Fixed<Kind>, species: [Species]
    /// By kind and signal: whether that could change anything in one of it.
    private let pushed: Fixed<Bool>
    private let homes: [Def: HomeRule], passages: [Def: PassageRule], policies: [Def: TestList]
    /// The kinds of homes in which somebody can find an egg, by their names.
    let eggsLieIn: [Def]
    /// The kinds of ways that come and go by themselves.
    let tides: [Def]
    let lines: [FounderLine]
    /// Those for two who meet on a visit, by their names.
    let pairings: [PairingRule]
    /// Whatever some illness forbids.
    let withheld: Set<Def>

    /// Every age in seconds at which a stage or a window begins or ends, by where it is counted from. Each makes a boundary.
    let agesFromBeginning: [Int], agesFromHatching: [Int]
    /// And those at which something in a body is settled for good.
    let settlesFromBeginning: [Int], settlesFromHatching: [Int]
    let systems: [System]

    /// Everything that can take place, actions and happenings, in the order of their names.
    let events: [Def]

    /// The place of an action among the actions, or -1.
    @inline(__always) func actionAt(_ d: Def) -> Int { placeOf[d].action }
    @inline(__always) func action(_ d: Def) -> Action { actions[placeOf[d].action] }
    func happening(_ d: Def) -> Happening { happenings[placeOf[d].happening] }
    /// Whether customs grow after an action or a happening.
    func breedsCustoms(_ event: Def) -> Bool { let at = actionAt(event); return at >= 0 ? actions[at].breedsCustoms : isHappening(event) && happening(event).breedsCustoms }
    /// The first action of a caretaker, by name, that is what a hand does.
    func byHand(_ how: HandMove) -> Int? { actions.indices.first { actions[$0].byHand == how && !actions[$0].byCreature } }
    /// How many generations back two may not be related who promise themselves to each other.
    var bondsNotWithin: Int { actions.all.filter { $0.bond == .begins }.map(\.notWithin).max() ?? 0 }
    func isHappening(_ d: Def) -> Bool { placeOf[d].happening >= 0 }
    func illness(_ d: Def) -> Illness { illnesses[placeOf[d].illness] }
    @inline(__always) func kind(_ d: Def) -> Kind { kinds[placeOf[d].kind] }
    func isPushed(_ kind: Def, by signal: Int) -> Bool { pushed[placeOf[kind].kind * signals.count + signal] }
    func species(_ d: Def) -> Species { species[placeOf[d].species] }
    func home(_ d: Def) -> HomeRule { homes[d]! }
    func passage(_ d: Def) -> PassageRule { passages[d]! }
    func policy(_ d: Def) -> TestList { policies[d]! }
    /// By the name of a kind of home what whoever plays can ask for only there.
    public func callsUp(in home: String) -> String? { book.find(home).flatMap { homes[$0] }.flatMap { $0.callsUp == none ? nil : book.names[$0.callsUp] } }
    /// And in which of its places somebody can find an egg.
    public func eggLies(in home: String) -> String? { book.find(home).flatMap { homes[$0] }.flatMap { $0.eggLiesIn == none ? nil : book.names[$0.eggLiesIn] } }
    /// Whether a state is one that anybody can see.
    public func isVisible(_ state: String) -> Bool { book.find(state).map { book[$0]["visible"].flag ?? false } ?? false }

    deinit {
        tests.free(); factors.free(); partTests.free(); emissions.free(); makings.free(); pulls.free(); hopes.free(); starts.free(); uses.free(); numbers.free(); influences.free(); states.free(); traits.free(); readings.free()
        channels.free(); directions.free(); paces.free(); dimensions.free(); learnFrom.free(); company.free(); windows.free(); actions.free(); afterwards.free(); happenings.free(); allocations.free(); placeOf.free(); kinds.free(); pushed.free()
        for plan in [onStates, onThings, onPlaces, onTraits, onParts] { plan.bySignal.free() }
    }

    public init(_ book: Book) throws {
        self.book = book
        let r = Making(book)
        guard let rulesOfWorld = book.all("WorldRulesDefinition").first else { throw Unreadable("there are no rules of every world") }
        world = try WorldRules(book[rulesOfWorld])
        let steps = world.stepSeconds, every = world.chanceEvery
        signals = r.defs[.signal]!

        windows = Fixed(r.windows.map { d in
            let e = book[d], after = e["afterClosing"].text ?? ""
            return Window(opens: (e["opensAtDay"].number ?? 0) * Double(day), closes: e["closesAtDay"].number, since: r.since(e["countsFrom"]), locks: after == "Irreversible",
                          left: after == "Irreversible" ? 0.0 : after == "Resistant" ? e["plasticityAfterClosing"].number ?? 0 : 1.0, curve: Opening(rawValue: e["plasticityCurve"].text ?? "") ?? .peaked)
        })
        stages = book.all("LifeStageDefinition").map { d in
            let e = book[d]
            return Stage(def: d, since: r.since(e["countsFrom"]), starts: secondsIn(e["startsAtDay"].number ?? 0), ends: e["endsAtDay"].number.map(secondsIn) ?? Int.max)
        }
        let states = r.defs[.state]!.map { d in
            let e = book[d]
            return StateRule(def: d, rest: e["restingLevel"].number ?? .nan, half: e["halfLifeHours"].number.map { $0 * Double(hour) } ?? .nan, visible: e["visible"].flag ?? false,
                             describes: Describes(rawValue: e["describes"].text ?? "") ?? .creature, during: r.during(e["during"]), onlyIfNamed: e["onlyIfNamed"].flag ?? false, starting: e["startingLevel"].number ?? 0)
        }
        self.states = Fixed(states)
        paceWidth = steps + 1
        paces = Fixed(states.flatMap { state in (0...steps).map { s in
            let left = state.half.isNaN ? 1.0 : exp2(-Double(s) / state.half)
            return Pace(left: left, each: state.half.isNaN ? Double(s) : state.half / ln2 * (1.0 - left))
        } })
        traits = Fixed(r.defs[.trait]!.map { d in
            let e = book[d]
            return TraitRule(def: d, rest: e["restingLevel"].number ?? .nan, half: e["halfLifeHours"].number.map { $0 * Double(hour) } ?? .nan, window: r.window(e["developsDuring"]),
                             starting: e["startingLevel"].number ?? 0, isCharacter: e["aspect"].text == "Character")
        })
        genes = r.defs[.gene]!.map { Gene(def: $0, expression: book[$0]["geneExpression"].text ?? "", alone: book[$0]["unmatched"].text == "Alone", added: book[$0]["combining"].text == "Added") }
        channels = Fixed(r.defs[.channel]!.map { d in
            let e = book[d], primitive = e["primitive"].text ?? ""
            return Channel(def: d, window: r.window(e["developsDuring"]), half: (e["halfLifeHours"].number ?? 1) * Double(hour), starting: e["startingLevel"].number ?? 0,
                           goesRound: e["goesRound"].flag ?? false, joinsAt: primitive == "Joining" ? e["joinsAt"].number : nil)
        })
        directions = Fixed(r.defs[.direction]!.map { Direction(def: $0, window: r.window(book[$0]["developsDuring"]), counts: book[$0]["leaningCounts"].number ?? 1) })
        favors = r.defs[.direction]!.map { Set(book[$0]["favors"].list.map { r.at(.channel, $0) }) }
        readings = Fixed(r.defs[.reading]!.map { d in
            let e = book[d], made = e["reckonedFrom"]
            let how: Reading.Made
            switch made["@class"].text {
            case "BetweenTwo": how = .between(Tie(rawValue: made["tie"].text ?? "") ?? .known, caredFor: made["caredFor"].isNull ? none : r.dimension(made["caredFor"]), eases: made["easesHalfLifeDays"].number ?? .nan)
            case "Age": how = .age(r.since(made["ageSince"]))
            case "Ratio": how = .ratio(portion: r.quantity(made["portion"]), over: r.quantity(made["over"]), whenNone: made["whenNone"].number ?? 0)
            case "BodyMeasure": how = .body(Gathers(rawValue: made["gathers"].text ?? "") ?? .sum, multiplies: r.numbers(made["multiplies"].list.map { r.at(.channel, $0) }), parts: r.partTests(made["where"]))
            case "HeadCount": how = .heads(Within(rawValue: made["within"].text ?? "") ?? .place, made["includes"].texts.reduce([]) { $0.union(Counted.names[$1] ?? []) }, affords: r.affordances(made["needsAffordance"]))
            default: r.wrong("\(book.names[d]) is reckoned from nothing known"); how = .age(.hatching)
            }
            return Reading(def: d, fullAt: e["fullAt"].number ?? 1, made: how, scaled: r.factors(e["scaledBy"]))
        })
        allocations = Fixed(book.all("AllocationDefinition").map { d in
            let e = book[d]
            return Allocation(uses: r.uses(e["uses"]), among: e["sharedAmong"].isNull ? nil : r.at(.reading, e["sharedAmong"]), further: e["furtherShare"].number ?? 1)
        })
        let dimensions = r.dimensions.map { d in
            let e = book[d], late = e["delay"]
            return Dimension(def: d, state: r.at(.state, e["learnsFrom"]), good: e["goodWhen"].text == "Rises" ? 1.0 : -1.0, credits: RoleList(e["credits"]), half: e["evidenceForHalf"].number ?? 1,
                             fades: (e["fadesHalfLifeDays"].number ?? 1) * Double(day), kindShare: e["kindShare"].number ?? 0, lasting: e["lastingShare"].number ?? 0,
                             window: e["imprintsDuring"].isNull ? none : r.window(e["imprintsDuring"]), watching: e["watchingShare"].number ?? 0, scaled: r.factors(e["scaledBy"]), watched: r.factors(e["watchingScaledBy"]), creditsAnswer: e["credits"].texts.contains("Answer"),
                             delay: late.isNull ? nil : Dimension.Delay(signal: late["signal"].isNull ? none : r.at(.signal, late["signal"]), hours: late["hours"].number ?? 0, scaled: r.factors(late["scaledBy"]),
                                                                        creditHalf: (late["creditHalfLifeHours"].number ?? 1) * Double(hour), uneventful: late["uneventful"].number ?? 0, inVain: late["inVain"].number ?? 0))
        }
        self.dimensions = Fixed(dimensions)
        var learn = [Dimensions](repeating: 0, count: states.count)
        for (i, d) in dimensions.enumerated() { learn[d.state] |= 1 << UInt64(i) }
        learnFrom = Fixed(learn)
        drives = book.all("DriveDefinition").map { (r.during(book[$0]["during"]), r.dimension(book[$0]["seeks"]), r.factors(book[$0]["scaledBy"])) }
        company = Fixed(signals.map { book[$0]["makesUpForHours"].number ?? 0 })

        // By what they push: the states of a creature, those of things and places, and what develops.
        let count = signals.count
        var rows: [Influence] = []
        func plan(_ wanted: (Influence, Sort) -> Bool) -> Plan {
            var steady: [[Influence]] = [[], []], bySignal = [[Influence]](repeating: [], count: 2 * count)
            for (one, sort) in r.influences where wanted(one, sort) {
                for phase in one.during.phases { if one.cause.sort == .signal { bySignal[phase.rawValue * count + one.cause.at].append(one) } else { steady[phase.rawValue].append(one) } }
            }
            func add(_ some: [Influence]) -> Range<Int> { rows += some; return rows.count - some.count..<rows.count }
            return Plan(steady: (add(steady[0]), add(steady[1])), bySignal: Fixed(bySignal.map(add)), signals: count)
        }
        onStates = plan { $1 == .state && states[$0.effect].describes == .creature }
        onThings = plan { $1 == .state && states[$0.effect].describes == .thing }
        onPlaces = plan { $1 == .state && states[$0.effect].describes == .place }
        onTraits = plan { $1 == .trait }
        onParts = plan { $1 == .channel || $1 == .direction }
        influences = Fixed(rows)

        let actions = book.all("ActionDefinition").enumerated().map { Action(r, def: $1, at: $0) }
        self.actions = Fixed(actions)
        ofCreatures = actions.filter(\.byCreature).map(\.at)
        let calledUp = Set(book.all("HomeKindDefinition").compactMap { book[$0]["callsUp"].text.flatMap(book.find) })
        looksOn = actions.first { !$0.byCreature && $0.involves.isEmpty && !calledUp.contains($0.def) }?.def
        afterwards = Fixed(actions.flatMap { a in (0..<count).map { s in a.emits.allSatisfy { r.emissionRows[$0].signal != s || r.emissionRows[$0].after >= 0 } } })
        longestSign = max(0, actions.map(\.answered).max() ?? 0)
        let happenings = book.all("HappeningDefinition").map { Happening(r, def: $0, every: every) }
        self.happenings = Fixed(happenings)
        events = (actions.map(\.def) + happenings.map(\.def)).sorted()
        illnesses = book.all("IllnessDefinition").map { d in
            let e = book[d]
            return Illness(def: d, during: r.during(e["during"]), sets: r.tests(e["setsInWhen"]), clears: r.tests(e["clearsWhen"]), emits: r.emissions(e["emits"]), fatalAfter: e["fatalAfterHours"].number,
                           rescue: e["rescueHours"].number ?? 0, relief: Set(e["relievedBy"].texts.compactMap(book.find)), withheld: Set(e["withheld"].texts.compactMap(book.find)),
                           signs: e["warningSign"].texts.compactMap(book.find))
        }
        withheld = illnesses.reduce([]) { $0.union($1.withheld) }
        cycles = book.all("CycleDefinition").map { Cycle(def: $0, signal: r.at(.signal, book[$0]["signal"]), yearly: book[$0]["period"].text == "Year", peak: book[$0]["peaksAt"].number ?? 0, everyHours: book[$0]["everyHours"].number ?? .nan) }

        let things = onThings, places = onPlaces
        let kinds = (book.all("ThingKindDefinition") + book.all("PlaceKindDefinition")).map { d -> Kind in
            let e = book[d], starts = r.starts(e["startsWith"]), emits = r.emissions(e["emits"])
            var kind = Kind(def: d, emits: emits, starts: starts, goneWhen: r.tests(e["goneWhen"]), letsThrough: r.factors(e["letsThroughScaledBy"]), offers: r.affordances(e["offersAffordance"]), givesAround: emits.contains { r.emissionRows[$0].to == .around })
            let plan = e["@class"].text == "ThingKindDefinition" ? things : places, names = Set(starts.map { r.startRows[$0].state })
            kind.drifts = names.contains { !states[$0].half.isNaN } || plan.steady(.hatched).contains { names.contains(rows[$0].effect) }
            // Whether it is only ever gone by what its own states come to. Then it stays as long as those do.
            let asked = e["goneWhen"].list.flatMap { t -> [JSON] in !t["anyOf"].list.isEmpty ? t["anyOf"].list : !t["noneOf"].list.isEmpty ? t["noneOf"].list : [t] }
            kind.goneByItself = !asked.allSatisfy { $0["@class"].text == "QuantityTest" && $0["of"].text == "Self" && r.quantity($0["quantity"]).sort == .state }
            return kind
        }
        self.kinds = Fixed(kinds)
        pushed = Fixed(kinds.flatMap { kind in
            let plan = book[kind.def]["@class"].text == "ThingKindDefinition" ? things : places, names = Set(kind.starts.map { r.startRows[$0].state })
            return (0..<count).map { s in plan.by(s, .hatched).contains { names.contains(rows[$0].effect) } }
        })
        var ages: [String: OldAge] = [:]
        for d in book.all("OldAgeDefinition") {
            let e = book[d]
            let one = OldAge(def: d, full: e["fullLifeDays"].number ?? 0, goodbye: e["goodbyeDays"].number ?? 0, near: e["nearDays"].number ?? 0,
                             longer: r.pulls(e["longerBy"], weight: "moreDays"), onlyWhen: r.tests(e["onlyWhen"]), signs: e["warningSign"].texts.compactMap(book.find))
            for name in e["comesTo"].texts { ages[name] = one }
        }
        let species = book.all("SpeciesDefinition").map { d in
            let e = book[d]
            var temper: Temper?
            if let name = e["temper"].text, let at = book.find(name) {
                let t = book[at]
                temper = Temper(boredom: r.pull(t["boredom"]), caution: r.pull(t["caution"]), curiosity: r.pull(t["curiosity"]), noise: r.pull(t["noise"]), step: t["boredomStep"].number ?? 0, halfLifeHours: t["boredomHalfLifeHours"].number ?? 1,
                                halfKnownHours: t["halfKnownAfterHours"].number ?? 1, newAgainDays: t["newAgainHalfLifeDays"].number ?? 1, watchedShare: t["watchedKnownShare"].number ?? 0, kindsShare: t["kindsKnownShare"].number ?? 0,
                                visitDays: t["visitHalfLifeDays"].number ?? 1, visitStep: t["visitStep"].number ?? 0, comingLasts: t["comingLastsSeconds"].int ?? 0, walkingOnLasts: t["walkingOnLastsSeconds"].int ?? 0, contentHours: t["contentForHours"].number ?? 0,
                                custom: r.pull(t["custom"]), customStep: t["customStep"].number ?? 0, customWithin: t["customWithinSeconds"].int ?? 0)
            }
            return Species(def: d, temper: temper, travel: r.factors(e["travelScaledBy"]), hatches: r.tests(e["hatchesWhen"]), core: e["core"].text.flatMap(book.find) ?? none, mostParts: e["bodyLimits"]["mostParts"].int ?? 0,
                           startsWith: e["startsWith"].list.map { (r.at(.state, $0["state"]), $0["level"].number ?? 0) }, oldAge: ages[book.names[d]], lain: secondsIn(e["foundAtDay"].number ?? 0))
        }
        self.species = species
        homes = Dictionary(uniqueKeysWithValues: book.all("HomeKindDefinition").map { d in
            let e = book[d]
            return (d, HomeRule(def: d, most: e["mostInWorld"].int ?? 1, opens: e["opensWith"].list.map(r.def), passages: e["opensPassages"].list.map { (r.def($0["passageKind"]), r.def($0["oneEnd"]), r.def($0["otherEnd"])) }, policy: r.def(e["policy"]),
                                emits: r.emissions(e["emits"]), callsUp: e["callsUp"].isNull ? none : r.def(e["callsUp"]), eggLiesIn: e["eggLiesIn"].isNull ? none : r.def(e["eggLiesIn"])))
        })
        eggsLieIn = book.all("HomeKindDefinition").filter { !book[$0]["eggLiesIn"].isNull }
        passages = Dictionary(uniqueKeysWithValues: book.all("PassageKindDefinition").map { ($0, PassageRule(open: book[$0]["startsOpen"].number ?? 1, seconds: book[$0]["travelSeconds"].int ?? 0, onlyWhen: r.tests(book[$0]["onlyWhen"]))) })
        tides = passages.filter { !$0.value.onlyWhen.isEmpty }.map(\.key).sorted()
        lines = book.all("LineDefinition").map { FounderLine(def: $0, species: r.def(book[$0]["ofSpecies"]), home: r.def(book[$0]["foundIn"])) }
        policies = Dictionary(uniqueKeysWithValues: book.all("HomePolicyDefinition").map { ($0, r.tests(book[$0]["admitWhen"])) })
        pairings = book.all("PairingDefinition").filter { book[$0]["meetIn"].texts.contains("Visit") }.map { d in
            // What it has to think of the other is a test like any other, only that the schema knows by its place which one.
            var liking = book[d]["liking"].record; if !liking.isEmpty { liking["@class"] = .text("ExpectationTest") }
            return PairingRule(def: d, play: Set(book[d]["play"].texts.compactMap(book.find)), liking: r.tests(.list(liking.isEmpty ? [] : [.record(liking)])), also: r.tests(book[d]["alsoWhen"]))
        }

        func rank(_ all: [Def]) -> [Int] { var found = [Int](repeating: none, count: book.names.count); for (i, d) in all.enumerated() { found[d] = i }; return found }
        let a = rank(actions.map(\.def)), h = rank(happenings.map(\.def)), i = rank(illnesses.map(\.def)), k = rank(kinds.map(\.def)), s = rank(species.map(\.def))
        placeOf = Fixed(book.names.indices.map { (action: a[$0], happening: h[$0], illness: i[$0], kind: k[$0], species: s[$0]) })

        var ends: [Since: Set<Int>] = [.beginning: [], .hatching: []], settles: [Since: [Int]] = [.beginning: [], .hatching: []]
        for d in book.all("LifeStageDefinition") + book.all("WindowDefinition") {
            for name in ["startsAtDay", "endsAtDay", "opensAtDay", "closesAtDay"] { if let days = book[d][name].number { ends[r.since(book[d]["countsFrom"])]!.insert(secondsIn(days)) } }
        }
        for w in windows.all where w.locks { if let closes = w.closes { settles[w.since]!.append(secondsIn(closes)) } }
        agesFromBeginning = ends[.beginning]!.sorted(); agesFromHatching = ends[.hatching]!.sorted()
        settlesFromBeginning = settles[.beginning]!; settlesFromHatching = settles[.hatching]!
        systems = try System.all(in: book)
        tests = Fixed(r.testRows); factors = Fixed(r.factorRows); partTests = Fixed(r.partRows); emissions = Fixed(r.emissionRows); makings = Fixed(r.makingRows); pulls = Fixed(r.pullRows)
        hopes = Fixed(r.hopeRows); starts = Fixed(r.startRows); uses = Fixed(r.useRows); numbers = Fixed(r.numberRows)
        guard dimensions.count <= 64 else { throw Unreadable("there are more than 64 dimensions") }
        guard r.problems.isEmpty else { throw Unreadable("these definitions can't be lived by: " + r.problems.prefix(5).joined(separator: "; ")) }
    }

    /// For how many seconds something that follows can still be what came of it, before anybody's own pace counts (section 9, Delays).
    func paysOff(_ trace: Trace) -> Double {
        if trace.sign != none { let own = action(trace.sign).paysOff; if own >= 0 { return Double(own) } }
        return dimensions[trace.dimension].delay!.hours * Double(hour)
    }

    /// How open development is at an age in seconds (section 7).
    func plasticity(_ window: Int, _ age: Double) -> Double {
        let w = windows[window]
        if age < w.opens { return 0.0 }
        guard let days = w.closes, age < days * Double(day) else { return w.left }
        let u = (age - w.opens) / (days * Double(day) - w.opens)
        if w.curve == .constant { return 1.0 }
        if w.curve == .falling { return 1.0 - (1.0 - w.left) * u }
        return w.left + (1.0 - w.left) * (1.0 - abs(2.0 * u - 1.0))
    }

    // ---- Making it ready ----

    /// Gathers the rows while the rules are made. What can't be understood is a problem, and with any of those there are no rules.
    final class Making {
        let book: Book
        fileprivate(set) var defs: [Sort: [Def]] = [:]
        private var sorts: [Def: Quantity] = [:]
        private(set) var testRows: [Test] = [], factorRows: [Factor] = [], partRows: [PartTest] = [], emissionRows: [Emission] = [], makingRows: [Living.Making] = [], pullRows: [Pull] = [], hopeRows: [Hope] = [], startRows: [Start] = [], useRows: [Use] = [], numberRows: [Int] = []
        private(set) var problems: [String] = []
        let windows: [Def], dimensions: [Def]
        private let affordanceAt: [Def: Int]
        private var circumstances: [Def: TestList] = [:]

        init(_ book: Book) {
            self.book = book
            windows = book.all("WindowDefinition"); dimensions = book.all("DimensionDefinition")
            affordanceAt = Dictionary(uniqueKeysWithValues: book.all("AffordanceDefinition").enumerated().map { ($1, $0) })
            for (name, sort) in [("GeneDefinition", Sort.gene), ("SignalDefinition", .signal), ("StateDefinition", .state), ("TraitDefinition", .trait), ("ReadingDefinition", .reading), ("GrowthChannelDefinition", .channel), ("DirectionDefinition", .direction)] {
                defs[sort] = book.all(name)
                for (i, d) in defs[sort]!.enumerated() { sorts[d] = Quantity(sort: sort, at: i) }
            }
            if affordanceAt.count > 64 { wrong("there are more than 64 affordances") }
        }

        func wrong(_ what: String) { problems.append(what) }
        func def(_ name: JSON) -> Def {
            guard let text = name.text, let d = book.find(text) else { wrong("nothing is called \(name.text ?? "nothing")"); return 0 }
            return d
        }
        func quantity(_ name: JSON) -> Quantity {
            guard let q = sorts[def(name)] else { wrong("\(name.text ?? "?") is no quantity"); return Quantity(sort: .state, at: 0) }
            return q
        }
        func at(_ sort: Sort, _ name: JSON) -> Int {
            let q = quantity(name)
            if q.sort != sort { wrong("\(name.text ?? "?") is something else than was expected") }
            return q.at
        }
        func window(_ name: JSON) -> Int { windows.firstIndex(of: def(name)) ?? { wrong("\(name.text ?? "?") is no window"); return 0 }() }
        func dimension(_ name: JSON) -> Int { dimensions.firstIndex(of: def(name)) ?? { wrong("\(name.text ?? "?") is no dimension"); return 0 }() }
        func during(_ name: JSON) -> During { During(rawValue: name.text ?? "Hatched") ?? { wrong("nothing is during \(name.text ?? "?")"); return .hatched }() }
        func since(_ name: JSON) -> Since { Since(rawValue: name.text ?? "") ?? { wrong("nothing counts from \(name.text ?? "?")"); return .hatching }() }
        func curve(_ name: JSON) -> Curve { Curve(rawValue: name.text ?? "") ?? { wrong("there is no curve \(name.text ?? "?")"); return .linear }() }
        func role(_ name: JSON) -> RoleList.Place {
            guard !name.isNull, let role = Role(rawValue: name.text ?? "") else { if !name.isNull { wrong("there is no role \(name.text ?? "?")") }; return .itself }
            return RoleList.Place(rawValue: UInt8(role.number))!
        }
        func affordances(_ names: JSON) -> UInt64 { names.list.reduce(0) { $0 | 1 << UInt64(affordanceAt[def($1)] ?? 0) } }

        func tests(_ parts: JSON) -> TestList {
            let all = parts.list, start = testRows.count
            testRows.append(contentsOf: all.map { _ in Test(kind: .anyOf) })
            for (i, part) in all.enumerated() { testRows[start + i] = test(part) }
            return start..<start + all.count
        }
        private func test(_ e: JSON) -> Test {
            var t = Test(kind: .quantity)
            t.low = e["atLeast"].number ?? -.infinity; t.high = e["below"].number ?? .infinity
            switch e["@class"].text {
            case "QuantityTest":
                t.quantity = quantity(e["quantity"]); t.of = role(e["of"]); t.about = role(e["about"])
                if let most = e["atMost"].number { t.most = most; t.hasMost = true }
            case "StageTest":
                let stage = book[def(e["duringStage"])]
                t.kind = .stage; t.def = def(e["duringStage"]); t.since = since(stage["countsFrom"]); t.starts = secondsIn(stage["startsAtDay"].number ?? 0); t.ends = stage["endsAtDay"].number.map(secondsIn) ?? Int.max
            case "LastDaysTest": t.kind = .lastDays; t.wanted = e["nearItsEnd"].flag ?? true
            case "ExpectationTest": t.kind = .expects; t.dimension = dimension(e["expects"]); t.about = role(e["about"]); t.firsthand = e["firsthand"].flag ?? false
            case "CircumstanceTest":
                t.kind = .circumstance
                let d = def(e["circumstance"])
                if circumstances[d] == nil { circumstances[d] = 0..<0; circumstances[d] = tests(book[d]["onlyWhen"]) }
                t.list = circumstances[d]!; t.def = d
            case "AnyOfTest": t.kind = .anyOf; t.list = tests(e["anyOf"])
            case "NoneOfTest": t.kind = .noneOf; t.list = tests(e["noneOf"])
            default: wrong("there is no test \(e["@class"].text ?? "?")")
            }
            return t
        }

        func factors(_ parts: JSON) -> FactorList {
            let start = factorRows.count
            for e in parts.list {
                var f = Factor(kind: .quantity)
                f.curve = curve(e["curve"]); f.inverted = e["inverted"].flag ?? false
                switch e["@class"].text {
                case "QuantityFactor": f.quantity = quantity(e["quantity"]); f.of = role(e["of"]); f.about = role(e["about"])
                case "ExpectationFactor": f.kind = .expects; f.dimension = dimension(e["expects"]); f.about = role(e["about"]); f.firsthand = e["firsthand"].flag ?? false; f.side = e["side"].text == "Good" ? 1.0 : -1.0
                case "HowWellFactor": f.kind = .howWell; f.otherwise = e["howWellOr"].number ?? 0
                case "NewnessFactor": f.kind = .newness; f.about = role(e["newness"])
                default: wrong("there is no factor \(e["@class"].text ?? "?")")
                }
                factorRows.append(f)
            }
            return start..<factorRows.count
        }

        func partTests(_ parts: JSON) -> Range<Int> {
            let start = partRows.count
            for e in parts.list {
                switch e["@class"].text {
                case "MeasureTest": partRows.append(PartTest(kind: .measure, at: at(.channel, e["channel"]), low: e["atLeast"].number ?? -.infinity, high: e["below"].number ?? .infinity))
                case "DirectionTest": partRows.append(PartTest(kind: .direction, at: at(.direction, e["wentToward"])))
                case "RegionTest": partRows.append(PartTest(kind: .region, at: def(e["growsFrom"])))
                case "ItselfTest": partRows.append(PartTest(kind: .itself, wanted: e["bodyItself"].flag ?? true))
                default: wrong("there is no test of a part \(e["@class"].text ?? "?")")
                }
            }
            return start..<partRows.count
        }

        func pull(_ e: JSON) -> Pull { Pull(weight: e["weight"].number ?? 0, factors: factors(e["scaledBy"])) }
        private func rows<Row>(_ into: inout [Row], _ new: [Row]) -> Range<Int> { into += new; return into.count - new.count..<into.count }
        func pulls(_ all: JSON, weight: String = "weight") -> PullList { let new = all.list.map { Pull(weight: $0[weight].number ?? 0, factors: factors($0["scaledBy"])) }; return rows(&pullRows, new) }
        func hopes(_ all: JSON) -> Range<Int> { let new = all.list.map { Hope(seeks: dimension($0["seeks"]), from: RoleList($0["from"])) }; return rows(&hopeRows, new) }
        func starts(_ all: JSON) -> Range<Int> { let new = all.list.map { Start(state: at(.state, $0["state"]), level: $0["level"].number ?? 0) }.sorted { $0.state < $1.state }; return rows(&startRows, new) }
        func uses(_ all: JSON) -> Range<Int> { let new = all.list.map { Use(channel: at(.channel, $0["channel"]), takes: $0["takes"].number ?? 0) }; return rows(&useRows, new) }
        func numbers(_ all: [Int]) -> Range<Int> { rows(&numberRows, all) }
        func makings(_ all: JSON) -> MakingList {
            let new = all.list.map { e in Living.Making(atStart: e["at"].text == "Start", toDoer: e["goesTo"].text == "Doer", howMany: e["howMany"].int ?? 1, kind: def(e["madeKind"]), usesUp: RoleList(e["usesUp"])) }
            return rows(&makingRows, new)
        }
        func emissions(_ all: JSON) -> EmissionList {
            let new = all.list.map { e -> Emission in
                if Receiver(rawValue: e["to"].text ?? "") == nil { wrong("nothing is given to \(e["to"].text ?? "?")") }
                return Emission(signal: at(.signal, e["signal"]), level: e["level"].number ?? 0, to: Receiver(rawValue: e["to"].text ?? "") ?? .doer, after: e["afterSeconds"].int ?? -1, tests: tests(e["onlyWhen"]), factors: factors(e["scaledBy"]),
                                dimensions: expectations(in: e["onlyWhen"].list + e["scaledBy"].list))
            }
            return rows(&emissionRows, new)
        }

        /// The dimensions of every expectation that these go by, also inside a circumstance or a reading.
        func expectations(in parts: [JSON]) -> Dimensions {
            var found: Dimensions = 0
            for part in parts {
                if !part["expects"].isNull { found |= 1 << UInt64(dimension(part["expects"])) }
                if !part["circumstance"].isNull { found |= expectations(in: book[def(part["circumstance"])]["onlyWhen"].list) }
                found |= expectations(in: part["anyOf"].list + part["noneOf"].list)
                if !part["quantity"].isNull, quantity(part["quantity"]).sort == .reading { found |= behind(part["quantity"]) }
            }
            return found
        }
        private func behind(_ reading: JSON) -> Dimensions {
            let e = book[def(reading)], made = e["reckonedFrom"]
            var found = expectations(in: e["scaledBy"].list)
            if !made["caredFor"].isNull { found |= 1 << UInt64(dimension(made["caredFor"])) }
            for key in ["portion", "over"] where !made[key].isNull && quantity(made[key]).sort == .reading { found |= behind(made[key]) }
            return found
        }

        /// Every influence in the order of their names, with the sort of what it pushes.
        lazy var influences: [(Influence, Sort)] = book.all("InfluenceDefinition").map { d in
            let e = book[d], effect = quantity(e["effect"]), per = Double(book[def(e["strengthPer"])]["lastsSeconds"].int ?? 1)
            let onlyWhen = tests(e["onlyWhen"]), scaledBy = factors(e["scaledBy"])
            // Channels and directions are pushed on in one plan, so there the directions come after all channels.
            return (Influence(name: d, cause: quantity(e["cause"]), effect: effect.sort == .direction ? defs[.channel]!.count + effect.at : effect.at, during: during(e["during"]), rate: (e["strength"].number ?? 0) / per, curve: curve(e["responseCurve"]), tests: onlyWhen, factors: scaledBy,
                              dimensions: expectations(in: e["onlyWhen"].list + e["scaledBy"].list + [.record(["quantity": e["cause"]])]), asks: !onlyWhen.isEmpty || !scaledBy.isEmpty, parts: partTests(e["where"])), effect.sort)
        }
    }
}

// ---- Systems ----

/// What can be read as it was when a step began.
struct Kept: OptionSet, Sendable {
    let rawValue: Int
    static let states = Kept(rawValue: 1), traits = Kept(rawValue: 2), body = Kept(rawValue: 4), committed = Kept(rawValue: 8), hatching = Kept(rawValue: 16)
    static let names: [String: Kept] = ["StateLevels": .states, "TraitLevels": .traits, "Body": .body, "CommittedBody": .committed, "Hatching": .hatching]
}

/// One system as the ontology has it. What it does is in `Stepper`, and its order and what it reads as it was come from here.
struct System {
    enum Does: String {
        case receiving = "System_Receiving", starting = "System_Starting", resolving = "System_Resolving", dying = "System_Dying", portraying = "System_Portraying", surrounding = "System_Surrounding"
        case deciding = "System_Deciding", physiology = "System_Physiology", wearing = "System_Wearing", development = "System_Development", committing = "System_Committing", hatching = "System_Hatching"
        case aging = "System_Aging", sickening = "System_Sickening", learning = "System_Learning"
    }
    var does: Does, atOnce: Bool, during: During, atStart: Kept

    static func all(in book: Book) throws -> [System] {
        try book.all("System").sorted { (book[$0]["order"].int ?? 0) < (book[$1]["order"].int ?? 0) }.map { d in
            let e = book[d]
            guard let does = Does(rawValue: book.names[d]) else { throw Unreadable("the ontology has a system that nothing runs: \(book.names[d])") }
            var kept: Kept = []
            for name in e["readsAtStart"].texts { guard let one = Kept.names[name] else { throw Unreadable("\(book.names[d]) reads \(name) as it was, and nobody keeps that") }; kept.insert(one) }
            return System(does: does, atOnce: e["phase"].text == "Boundary", during: During(rawValue: e["during"].text ?? "") ?? .both, atStart: kept)
        }
    }
}
