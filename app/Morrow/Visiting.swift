// Brings a visit together: the radio (Nearby), what is decided (Hosting), what life and its save get of it (VisitLife) and what is seen (VisitStage). The game calls it in the
// places that are marked "a visit" in Game.swift and MorrowApp.swift, and knows nothing else of it.
//
// Launch arguments: `-visit romp` stands still at one of the moments of `Rehearsal`, for pictures. `-visit meet` looks for a real friend at once, touches
// the first signs it sees, taps the nest, and writes down what happens: for two simulators on one Mac. With `-looks eddy` it tells the friend's
// phone of another body than Pip's.
import Foundation
import LivingAmongFriends
import MorrowBeasts
import MorrowCore
import MorrowFriends
import MorrowNearby
import Observation

/// What only life can say for a visit, and what it is told of it. `meets`: who of ours meets the guest, with its genes and looks, and the `Home` of its world, which has that
/// world's key and secret; nil for whoever can't. `egg`: how an egg looks that two have agreed on.
///
/// What the home keeps (`Dealings`) lies in the save of this life. Whatever comes of a visit goes to both in one step (`hears`, `takes`), and then it is saved. So wherever the app is
/// ended, both know of it or neither does.
struct VisitLife {
    /// What was agreed on before. Nil: this world has never met anybody. Throws if it can't be read.
    let knows: @MainActor () async throws -> Dealings?
    let meets: @MainActor (Being, MorrowFriends.Home?, MorrowFriends.Moment) async -> (pet: Hosting.Pet, home: MorrowFriends.Home)?
    /// The mind of ours as it is called (chance, and whether everything is to go quickly). And what goes on in it now, by who it is and by the key of its guest: asked every second. Nil: as before.
    let mind: @MainActor (UInt64, Bool) -> any Mind
    let thinks: @MainActor (EntityID, String) async -> (any Mind)?
    let egg: @MainActor (Offspring) async -> Egg?
    /// In which country its home is: there the nest was. Nil: nobody knows.
    let lies: @MainActor (Offspring) async -> String?
    /// What came of a visit, in its order, and what the home keeps from then on.
    let hears: @MainActor ([Hosting.Tells], Dealings) async -> Void
    /// Whether life has taken that egg, which then is no longer among what is kept. Until then it lies in the nest.
    let takes: @MainActor (Offspring, Dealings) async -> Bool
    /// Writes all of it down. Whether it is on the disk now.
    let saves: @MainActor () async -> Bool

    /// Who lives here. Nobody does before the game has said so (`Visiting.lives`), and then nobody can be called. Only in the simulator somebody stands in until then, for pictures and for two that meet.
    @MainActor static var own: VisitLife? = atFirst
    #if targetEnvironment(simulator)
    /// Pip, or the one after `-looks`.
    @MainActor private static var atFirst: VisitLife? {
        VisitLife(
            knows: { nil },
            meets: { b, kept, _ in
                func chance() -> String { (0..<2).map { _ in String(UInt64.random(in: .min ... .max), radix: 36) }.joined() }
                var home = kept ?? MorrowFriends.Home(worldKey: chance(), secret: Array(chance().utf8), run: chance()); let pet = Visiting.standsIn(b, world: home.worldKey)
                if !home.ours.contains(pet.parent.key) { home.ours.append(pet.parent.key); home.learn([Lineage(key: pet.parent.key, foundedIn: home.worldKey)]) }
                return (pet, home)
            },
            mind: { StandInMind(seed: $0, isEager: $1) }, thinks: { _, _ in nil }, egg: { Egg(StandInFamily.grows(from: $0)) }, lies: { _ in nil }, hears: { _, _ in }, takes: { _, _ in false }, saves: { true })
    }
    #else
    @MainActor private static var atFirst: VisitLife? { nil }
    #endif
}
extension VisitLife {
    /// Whoever is really lived here, by way of the game's own keeper. `saves` is the game's: only it knows what else belongs into a save.
    @MainActor init(_ keeper: Keeper, saves: @escaping @MainActor () async -> Bool) {
        self.init(
            knows: { let line = await keeper.friends; return try line.isEmpty ? nil : Dealings(reading: line) },
            meets: { b, kept, now in
                guard let told = await keeper.introduces(b.id) else { return nil }
                do { let ours = try Visitor(told); return (ours.pet, ours.home(kept, at: now)) } catch { print("life can't say who meets a guest: \(error)"); return nil }
            },
            mind: { _, _ in LivedMind() },
            thinks: { id, guest in
                // Life hasn't heard of the guest yet, or ours isn't there any more: then it wants nothing.
                guard let told = await keeper.mind(of: id, with: guest) else { return LivedMind() }
                do { return try LivedMind(told) } catch { print("nobody can read what it thinks: \(error)"); return nil }
            },
            egg: { child in
                guard let form = await keeper.form(ofChild: child.json.canonical) else { return nil }
                return await Task.detached(priority: .userInitiated) { Outer(form, few: true).egg }.value
            },
            lies: { await keeper.country(ofHome: $0.forHome) },
            hears: { all, kept in
                do { let line = try kept.line(); for no in await keeper.tell(all: all.map(\.told), friends: line) { print("life can't read what came of a visit: \(no)") } } catch { print("nobody can write down what was agreed on: \(error)") }
            },
            takes: { egg, kept in
                guard let told = kept.home.tells(of: egg) else { return false }; var after = kept; after.eggs.removeAll { $0.childKey == egg.childKey }
                do { try await keeper.tell(told, friends: after.line()); return true } catch { print("life can't read an egg yet: \(error)"); return false }
            },
            saves: saves)
    }
}

@MainActor @Observable final class Visiting {
    /// What stands in the sky in place of the day's line, and the words at the lower edge that belong to the visit. Nil and none: an ordinary day.
    private(set) var line: Encounter.Line?
    private(set) var words: [VisitWord] = []
    /// What a finger can touch in the land, and how often something was touched, so that the hand feels it.
    private(set) var targets: [VisitStage.Target] = []
    private(set) var touched = 0
    /// Somebody is called for, or here, or still on their way home.
    private(set) var isOn = false
    /// Nobody is here yet: the day's own words wait.
    private(set) var isAlone = false
    /// There is a nest that our player can help with, so a hand could come to show it.
    private(set) var canHelp = false
    /// Whether whoever plays wants a button for everything.
    @ObservationIgnored var everything: () -> Bool = { false }

    @ObservationIgnored private var hosting: Hosting?
    @ObservationIgnored private var nearby: Nearby?
    /// What was agreed on before, if this world has ever met anybody, and whether that is known already.
    private var kept: Dealings?
    private var isKnown = false
    @ObservationIgnored private var stage = VisitStage()
    @ObservationIgnored private var seed = UInt64.random(in: 1 ... .max)
    /// What is asked for is done one after the other, also when something has to be written first.
    @ObservationIgnored private var work: Task<Void, Never>?
    /// How whoever comes looks. Who grows a body of it is the game, as for everybody.
    @ObservationIgnored private var form: Form?
    /// How many eggs were laid into the nest, and in which country. Those that are to be laid there now: they are grown beside the main thread.
    @ObservationIgnored private var lain = (eggs: -1, country: "")
    @ObservationIgnored private var laid: (eggs: [Egg], isNew: Bool)?
    /// An egg that life has taken is shown by the nest until one sees life's own in its place: how many there were of those, and until when that is waited for. Without room there never is one.
    @ObservationIgnored private var swaps = (nestled: 0, until: 0.0)
    /// The eggs that life has by now. They don't lie in the nest any more.
    @ObservationIgnored private var taken: Set<String> = []
    /// Who of ours meets the guest, when it is to think of them again, and whether it is just doing that.
    @ObservationIgnored private var ours: EntityID?
    @ObservationIgnored private var thinksAt = 0.0
    @ObservationIgnored private var isThinking = false
    @ObservationIgnored private var t = 0.0
    @ObservationIgnored private var next = 0.0
    @ObservationIgnored private var over: Double?
    @ObservationIgnored private var unsaved = false
    @ObservationIgnored private var hasNews = false
    /// A moment that stands still. A real visit that plays itself. What was last written down of it.
    @ObservationIgnored private var isStill = false
    @ObservationIgnored private var isAuto = false
    @ObservationIgnored private var said: [String] = []
    @ObservationIgnored private var began = Date()

    // ---- The game begins ----

    /// Somebody is really lived here, and nobody has to stand in: from now on all that a visit asks of life, and all that comes of it, goes to them. Before `begin`.
    /// saves: writes the game down, and says whether that is on the disk.
    func lives(by keeper: Keeper, saves: @escaping @MainActor () async -> Bool) { VisitLife.own = VisitLife(keeper, saves: saves) }
    func begin(_ being: Being?) {
        #if targetEnvironment(simulator)
        let asked = Self.argument("visit")
        #else
        let asked: String? = nil
        #endif
        #if targetEnvironment(simulator)
        if let asked, let moment = Rehearsal(rawValue: asked), let being {
            isStill = true; isOn = true; stage = VisitStage(isSettled: moment != .coming)
            hosting = moment.play(Self.standsIn(being, world: "ours"), with: StandInFamily.friend, mind: { StandInMind(seed: UInt64(3 + $0), isEager: true) })
            kept = hosting.map { Dealings(home: $0.home, eggs: $0.eggs) }; return
        }
        #endif
        isAuto = asked == "meet"; guard asked == nil else { isKnown = true; if isAuto, let being { call(being) }; return }
        // Eggs that life hasn't taken yet it takes now, before anything is seen of the nest.
        Task { do { if let one = try await VisitLife.own?.knows() { kept = await takes(one) }; isKnown = true } catch { print("what was agreed on with friends can't be read: \(error)") } }
    }
    /// Whether anybody can be called: somebody is there who can meet them, and what has been agreed on before is known.
    func canCall(_ being: Being?) -> Bool { !isOn && isKnown && VisitLife.own != nil && being.map { $0.hatched != nil && $0.death == nil } == true }

    /// The player would like to meet a friend who sits beside them. The iPhone's own question comes now, the first time, and not before.
    func call(_ being: Being) {
        guard canCall(being), let life = VisitLife.own else { return }
        ours = being.id; isOn = true; over = nil; unsaved = false; form = nil; seed &+= 1
        Task { [weak self] in
            let met = await life.meets(being, self?.kept?.home, Self.now)
            guard let self else { return }; guard let met else { self.ends(); return }
            self.kept = Dealings(home: met.home, eggs: self.kept?.eggs ?? []); self.calls(met.pet, met.home, life.mind(self.seed, self.isAuto))
        }
    }
    private func calls(_ pet: Hosting.Pet, _ home: MorrowFriends.Home, _ mind: any Mind) {
        var patience = Patience(); if isAuto { patience.looking = 3600; patience.signs = 3600 } // another simulator can take minutes to get up
        let radio = Nearby(patience: patience); nearby = radio; began = Date()
        var h = Hosting(home, pet: pet, mind: mind, clock: Self.now); let asks = h.pass(to: t, clock: Self.now) + h.call(); hosting = h; run(asks); tell()
        Task { [weak self] in
            for await news in radio.news {
                guard let self, self.nearby === radio else { return }
                switch news { case .isNotAllowed(let no): self.hosting?.isNotAllowed(no); self.tell(); case .notes(let what): if self.isAuto { Self.tell("radio after \(String(format: "%.1f", Date().timeIntervalSince(self.began))) s: \(what)") }; case .meeting(let one): self.with { $0.hear(one) } }
            }
        }
    }
    private static var now: MorrowFriends.Moment { Int(Date().timeIntervalSince1970) }
    static func argument(_ n: String) -> String? { let a = ProcessInfo.processInfo.arguments; return a.firstIndex(of: "-" + n).flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil } }

    // ---- What the player does ----

    func say(_ w: VisitWord) {
        switch w {
        case .nest: touch(.nest)
        case .stop, .goodbye: if isStill { return }; with { $0.goodbye() }
        case .settings: break // whoever shows the word opens them
        }
    }
    func touch(_ what: VisitStage.Target.What) {
        switch what {
        case .signs(let id): touched += 1; with { $0.touch(id) }
        case .nest: if hosting?.pet.hasRoom == true { stage.helps() } else { stage.dips() }; with { $0.help() }
        }
    }
    /// A finger has come down there, and isn't lifted yet. The nest gives at once, and only a tap is a tap: whoever draws on from there has decided nothing.
    func pressed(_ what: VisitStage.Target.What) { if what == .nest { stage.dips() } }
    /// What VoiceOver says for it. Friends can say their signs to each other.
    func aloud(_ what: VisitStage.Target.What) -> String {
        switch what { case .signs(let id): hosting?.found.first { $0.id == id }?.signs.description ?? ""; case .nest: hosting?.canHelp == true ? VisitWord.nest.aloud : VisitWords.standard.aloud("nest.ours") }
    }
    /// The game goes on as always while somebody is here. Only the ball is for both.
    func did(_ d: Deed) { switch d { case .throwIt, .rollBall, .give(.ball): with { $0.play("Action_ChaseTogether", with: "ThingKind_Ball") }; default: break } }
    /// The app is put away (not only covered for a moment), and is back.
    func rest() { with { $0.rest() } }
    func wake() { with { $0.wake() } }

    private func with(_ what: (inout Hosting) -> [Hosting.Ask]) {
        guard !isStill, var h = hosting else { return }
        let asks = h.pass(to: t, clock: Self.now) + what(&h), tells = h.takeTells(); hosting = h; run(asks, tells); tell()
    }

    /// Everything in its order. Life and what the home keeps hear of it in one step, and that is on the disk before anything after it is told to the other phone. If it can't be
    /// written nothing after it is said, as if the app had ended just there, and the guest goes home. What is known here goes on being known, for a save that works again.
    private func run(_ asks: [Hosting.Ask], _ tells: [Hosting.Tells] = []) {
        guard !asks.isEmpty || !tells.isEmpty, let h = hosting, let nearby else { return }
        let keeps = asks.contains(.save) || !tells.isEmpty ? Dealings(home: h.home, eggs: (kept?.eggs ?? []) + h.eggs.filter { e in !taken.contains(e.childKey) && kept?.eggs.contains { $0.childKey == e.childKey } != true }) : nil
        if let keeps, keeps != kept { kept = keeps }
        let before = work
        work = Task { [weak self] in
            await before?.value
            if let keeps { await VisitLife.own?.hears(tells, keeps) }
            for ask in asks {
                guard let self, !self.unsaved else { return }
                switch ask {
                case .look: nearby.look()
                case .touch(let found): nearby.touch(found)
                case .say(let messages): nearby.say(messages)
                case .rest: nearby.rest()
                case .wake: nearby.wake()
                case .part: nearby.part()
                case .save: if await VisitLife.own?.saves() != true { self.unsaved = true; nearby.part(); self.tell(); return }
                }
            }
        }
    }

    /// Life takes the eggs that lie in the nest, and from then on they are eggs like any other. What it can't read yet stays there. Comes back with what is left.
    private func takes(_ all: Dealings) async -> Dealings {
        guard let life = VisitLife.own else { return all }; var left = all
        for egg in all.eggs { if await life.takes(egg, left) { taken.insert(egg.childKey); left.eggs.removeAll { $0.childKey == egg.childKey } } }
        return left
    }

    /// Ours thinks of its guest, beside the main thread. What it came to counts from then on.
    private func think() {
        guard t >= thinksAt, !isThinking, let life = VisitLife.own, let ours, let guest = hosting?.guest?.key, hosting?.part == .here else { return }
        thinksAt = t + 1; isThinking = true
        Task { [weak self] in
            let mind = await life.thinks(ours, guest)
            guard let self else { return }; self.isThinking = false
            if let mind, self.hosting?.guest?.key == guest { self.hosting?.mind = mind }
        }
    }

    // ---- From one picture to the next ----

    /// Before each step of the encounter.
    func step(_ dt: Double, _ scene: inout Encounter) {
        t += dt; if kept == nil && hosting == nil { return }
        // Eggs lie there until life takes them, also those of visits before this one.
        let lie = kept?.eggs ?? [], there = (eggs: lie.count, country: scene.world.place.country.id)
        if kept != nil, lain != there, let life = VisitLife.own {
            if lain.country != there.country { stage.goesOn(); laid = nil } // what lay in the other country stays there
            lain = there; swaps = (scene.nestled, t + 12); let isNew = hosting?.nest == .egg && hosting?.eggs.isEmpty == false
            Task { [weak self] in var all: [Egg] = []; for one in lie { if let id = await life.lies(one), id != there.country { continue }; if let egg = await life.egg(one) { all.append(egg) } }; if let self, self.lain == there { self.laid = (all, isNew) } }
        }
        if let now = laid, now.eggs.count >= stage.many || scene.nestled > swaps.nestled || t > swaps.until { laid = nil; stage.lies(now.eggs, isNew: now.isNew, scene) }
        stage.step(dt, hosting, &scene); guard isOn, t >= next else { return }; next = t + 0.25

        if let guest = hosting?.guest, form == nil { form = Form(Likeness(guest: guest.looks)); stage.comes(guest.name, &scene); hasNews = true }
        if !isStill { think() }
        if !isStill, var h = hosting {
            if let b = scene.who { h.ours = (b.states.sorted { $0.key < $1.key }.map { SeenLevel($0.key, $0.value) }, b.signs) }
            let asks = h.pass(to: t, clock: Self.now), tells = h.takeTells(); hosting = h; run(asks, tells); if isAuto { plays() }
            if case .over = h.part { over = over ?? t; if t - over! > 7, stage.isOver { ends() } }
        }
        tell(scene.who?.name); let l = stage.targets(hosting, scene); if l.count != targets.count || zip(l, targets).contains(where: { $0.what != $1.what || abs($0.x - $1.x) + abs($0.y - $1.y) + abs($0.wide - $1.wide) > 0.006 }) { targets = l }
    }
    func form(of id: EntityID) -> Form? { id == VisitStage.guest ? form : nil }
    /// For the picture after it: signs, and the nest. Whoever is there is drawn with everybody else.
    func things(_ creatures: CreatureRenderer, _ scene: Encounter) -> [CreatureRenderer.Thing] { do { return try stage.things(creatures, scene) } catch { print("a visit can't be drawn: \(error)"); return [] } }
    /// Whether anything that is said has changed since this was last asked.
    func news() -> Bool { defer { hasNews = false }; return hasNews }

    private func ends() { hosting = nil; nearby = nil; isOn = false; isAlone = false; canHelp = false; line = nil; words = []; targets = []; over = nil; form = nil; stage.clears(); hasNews = true
        // The guest has gone. Another one can have been called for by the time life has taken the eggs, so only they go.
        guard let kept, !kept.eggs.isEmpty else { return }; let before = work
        work = Task { [weak self] in await before?.value; guard let self else { return }; _ = await self.takes(kept); self.kept?.eggs.removeAll { self.taken.contains($0.childKey) }; _ = await VisitLife.own?.saves() }
    }
    @ObservationIgnored private var name: String?
    private func tell(_ name: String? = nil) {
        if let name { self.name = name }; guard let h = hosting else { return }
        let w = unsaved ? VisitWords.standard.line("unsaved", name: self.name, guest: h.guest?.name) : VisitWords.standard.line(h, name: self.name), l = Encounter.Line(name: w.says.isEmpty ? VisitWords.names(h, name: self.name) : "", says: w.says, aloud: w.aloud), all = VisitWord.all(h, everything: everything())
        let alone: Bool = switch h.part { case .calling, .signs, .coming: true; default: false }; if h.canHelp != canHelp { canHelp = h.canHelp }
        if l != line { line = l; hasNews = true }; if all != words { words = all; hasNews = true }; if alone != isAlone { isAlone = alone; hasNews = true }
    }

    // ---- Two simulators on one Mac ----

    /// At once, and not when a buffer is full.
    private static func tell(_ s: String) { FileHandle.standardOutput.write(Data(("visit: " + s + "\n").utf8)) }
    /// Does what two children would do, and says so, each thing once.
    private func plays() {
        guard let h = hosting else { return }
        func note(_ s: String) { if !said.contains(s) { said.append(s); Self.tell(s) } }
        if h.isNotAllowed { note("not allowed") }
        switch h.part {
        case .calling: note("calls")
        case .signs: if let f = h.found.first { note("signs " + f.signs.description); if !f.isTouched { touch(.signs(f.id)) } }
        case .coming: note("touched")
        case .here:
            note("here is \(h.guest?.name ?? "somebody")"); if h.isAway { note("away") } else if said.contains("away") { note("back") }
            if let d = h.doing { note("they do " + d.begun.wish.action) }; if h.canHelp { touch(.nest) }
            for e in h.eggs { note("egg " + e.childKey) }
        case .over(let why): note("over \(why)")
        }
    }
}

#if targetEnvironment(simulator)
private extension Visiting {
    /// Pip for whoever lives here, or the one after `-looks`.
    static func standsIn(_ b: Being, world: String) -> Hosting.Pet { let body = argument("looks"); return StandInFamily.pet(body ?? "pip", world: world, number: b.id, called: body.map { StandInFamily.body($0).name } ?? b.name) }
}
#endif
