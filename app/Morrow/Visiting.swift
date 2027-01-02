// Brings a visit together: the radio (Nearby), what is decided (Hosting), what is kept (Shelf) and what is seen (VisitStage). The game calls it in the
// places that are marked "a visit" in Game.swift and MorrowApp.swift, and knows nothing else of it.
//
// Launch arguments: `-visit romp` stands still at one of the moments of `Rehearsal`, for pictures. `-visit meet` looks for a real friend at once, touches
// the first signs it sees, says yes to the nest, and writes down what happens: for two simulators on one Mac. With `-looks eddy` it tells the friend's
// phone of another body than Pip's.
import Foundation
import MorrowBeasts
import MorrowCore
import MorrowFriends
import MorrowNearby
import Observation

/// What only life can say for a visit: who of ours meets the guest, with its genes and looks, in which world; what goes on in its mind (chance, and whether
/// everything is to go quickly); and who grows from an egg that two have agreed on.
struct VisitLife {
    let pet: @MainActor (Being, String) -> Hosting.Pet, mind: @MainActor (UInt64, Bool) -> any Mind, grows: @MainActor (Offspring) -> MorrowBeasts.Body
    /// Nil as long as app/Life can't say it. Then nobody can be called, and nobody is made up for it on a phone.
    @MainActor static var own: VisitLife? {
        #if targetEnvironment(simulator)
        // Whoever lives here is Pip, and tells of itself as Pip, or as the one after `-looks`.
        VisitLife(
            pet: { b, world in let body = Visiting.argument("looks"); return StandInFamily.pet(body ?? "pip", world: world, number: b.id, called: body.map { StandInFamily.body($0).name } ?? b.name) },
            mind: { StandInMind(seed: $0, isEager: $1) }, grows: { StandInFamily.grows(from: $0) })
        #else
        nil
        #endif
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
    /// Nobody is here yet, or the nest asks something: the day's own words wait.
    private(set) var isAlone = false

    @ObservationIgnored private var hosting: Hosting?
    @ObservationIgnored private var nearby: Nearby?
    @ObservationIgnored private var shelf: Shelf?
    /// What was agreed on before. Not there until it has been read.
    private var kept: Shelved?
    @ObservationIgnored private var stage = VisitStage()
    @ObservationIgnored private var seed = UInt64.random(in: 1 ... .max)
    /// What is asked for is done one after the other, also when something has to be written first.
    @ObservationIgnored private var work: Task<Void, Never>?
    /// How whoever comes looks. Who grows a body of it is the game, as for everybody.
    @ObservationIgnored private var form: Form?
    @ObservationIgnored private var lain = (eggs: -1, country: "")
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

    /// folder: where what is kept lies, or nil if nothing is to be read or written.
    func begin(_ being: Being?, folder: URL?) {
        #if targetEnvironment(simulator)
        let asked = Self.argument("visit")
        #else
        let asked: String? = nil
        #endif
        #if targetEnvironment(simulator)
        if let asked, let life = VisitLife.own, let moment = Rehearsal(rawValue: asked), let being {
            isStill = true; isOn = true; stage = VisitStage(isSettled: moment != .coming)
            hosting = moment.play(life.pet(being, "ours"), with: StandInFamily.friend, mind: { life.mind(UInt64(3 + $0), true) })
            kept = hosting.map { Shelved(home: $0.home, eggs: $0.eggs) }; return
        }
        #endif
        isAuto = asked == "meet"; guard let folder, asked == nil else { kept = .new(); if isAuto, let being { call(being) }; return }
        let shelf = Shelf(folder); self.shelf = shelf
        Task { do { var one = try await shelf.read() ?? .new(); one.goOn(at: Self.now); kept = one } catch { print("what was kept of friends can't be read: \(error)") } }
    }
    /// Whether anybody can be called: somebody is there who can meet them, and what has been agreed on before is known.
    func canCall(_ being: Being?) -> Bool { !isOn && kept != nil && VisitLife.own != nil && being.map { $0.hatched != nil && $0.death == nil } == true }

    /// The player would like to meet a friend who sits beside them. The iPhone's own question comes now, the first time, and not before.
    func call(_ being: Being) {
        guard canCall(being), let life = VisitLife.own, var kept else { return }
        let pet = life.pet(being, kept.home.worldKey)
        if !kept.home.ours.contains(pet.parent.key) { kept.home.ours.append(pet.parent.key); kept.home.learn([Lineage(key: pet.parent.key, foundedIn: kept.home.worldKey)]); self.kept = kept }
        var patience = Patience(); if isAuto { patience.looking = 3600; patience.signs = 3600 } // another simulator can take minutes to get up
        let radio = Nearby(patience: patience); nearby = radio; began = Date(); isOn = true; over = nil; unsaved = false; form = nil; seed &+= 1
        var h = Hosting(kept.home, pet: pet, mind: life.mind(seed, isAuto), clock: Self.now); let asks = h.pass(to: t, clock: Self.now) + h.call(); hosting = h; run(asks); tell()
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
        case .off: with { $0.refuse() }
        case .stop, .goodbye: if isStill { return }; with { $0.goodbye() }
        case .settings: break // whoever shows the word opens them
        }
    }
    func touch(_ what: VisitStage.Target.What) {
        touched += 1
        switch what { case .signs(let id): with { $0.touch(id) }; case .nest: with { $0.nest == .ours ? $0.withdraw() : $0.consent() } }
    }
    /// What VoiceOver says for it. Friends can say their signs to each other.
    func aloud(_ what: VisitStage.Target.What) -> String {
        switch what { case .signs(let id): hosting?.found.first { $0.id == id }?.signs.description ?? ""; case .nest: (hosting?.nest == .ours ? VisitWord.off : .nest).aloud }
    }
    /// The game goes on as always while somebody is here. Only the ball is for both.
    func did(_ d: Deed) { switch d { case .throwBall, .rollBall, .give(.ball): with { $0.play("Action_ChaseTogether") }; default: break } }
    /// The app is put away (not only covered for a moment), and is back.
    func rest() { with { $0.rest() } }
    func wake() { with { $0.wake() } }

    private func with(_ what: (inout Hosting) -> [Hosting.Ask]) {
        guard !isStill, var h = hosting else { return }
        let asks = h.pass(to: t, clock: Self.now) + what(&h); hosting = h; run(asks); tell()
    }

    /// Everything in its order. What is to be kept is on the disk before anything after it is told. If it can't be written nothing after it is said, as if
    /// the app had ended just there, and the guest goes home.
    private func run(_ asks: [Hosting.Ask]) {
        guard !asks.isEmpty, let h = hosting, let nearby else { return }
        let keeps = asks.contains(.save) ? Shelved(home: h.home, eggs: (kept?.eggs ?? []) + h.eggs.filter { e in kept?.eggs.contains { $0.childKey == e.childKey } != true }) : nil
        if let keeps, keeps != kept { kept = keeps }
        let before = work
        work = Task { [weak self, shelf] in
            await before?.value
            for ask in asks {
                guard let self, !self.unsaved else { return }
                switch ask {
                case .look: nearby.look()
                case .touch(let found): nearby.touch(found)
                case .say(let messages): nearby.say(messages)
                case .rest: nearby.rest()
                case .wake: nearby.wake()
                case .part: nearby.part()
                case .save: if let shelf, let keeps { do { try await shelf.write(keeps) } catch { print("not kept: \(error)"); self.unsaved = true; nearby.part(); self.tell(); return } }
                }
            }
        }
    }

    // ---- From one picture to the next ----

    /// Before each step of the encounter.
    func step(_ dt: Double, _ scene: inout Encounter) {
        t += dt; if kept == nil && hosting == nil { return }
        // Eggs lie there until life takes them, also those of visits before this one.
        if let eggs = kept?.eggs, lain != (eggs.count, scene.world.place.country.id) { lain = (eggs.count, scene.world.place.country.id); if let life = VisitLife.own { stage.lies(eggs.map(life.grows), scene) } }
        stage.step(dt, hosting, &scene); guard isOn, t >= next else { return }; next = t + 0.25

        if let guest = hosting?.guest, form == nil { form = Form(Likeness(guest: guest.looks)); stage.comes(guest.name, &scene); hasNews = true }
        if !isStill, var h = hosting {
            if let b = scene.who { h.ours = (b.states.sorted { $0.key < $1.key }.map { SeenLevel($0.key, $0.value) }, b.signs) }
            let asks = h.pass(to: t, clock: Self.now); hosting = h; run(asks); if isAuto { plays() }
            if case .over = h.part { over = over ?? t; if t - over! > 7, stage.isOver { ends() } }
        }
        tell(scene.who?.name); let l = stage.targets(hosting, scene); if l.count != targets.count || zip(l, targets).contains(where: { $0.what != $1.what || abs($0.x - $1.x) + abs($0.y - $1.y) + abs($0.wide - $1.wide) > 0.006 }) { targets = l }
    }
    func form(of id: EntityID) -> Form? { id == VisitStage.guest ? form : nil }
    /// For the picture after it: signs, and the nest. Whoever is there is drawn with everybody else.
    func things(_ creatures: CreatureRenderer, _ scene: Encounter) -> [CreatureRenderer.Thing] { do { return try stage.things(creatures, scene) } catch { print("a visit can't be drawn: \(error)"); return [] } }
    /// Whether anything that is said has changed since this was last asked.
    func news() -> Bool { defer { hasNews = false }; return hasNews }

    private func ends() { hosting = nil; nearby = nil; isOn = false; isAlone = false; line = nil; words = []; targets = []; over = nil; form = nil; stage.clears(); hasNews = true }
    @ObservationIgnored private var name: String?
    private func tell(_ name: String? = nil) {
        if let name { self.name = name }; guard let h = hosting else { return }
        let w = unsaved ? VisitWords.standard.line("unsaved", name: self.name, guest: h.guest?.name) : VisitWords.standard.line(h, name: self.name), l = Encounter.Line(name: w.says.isEmpty ? VisitWords.names(h, name: self.name) : "", says: w.says, aloud: w.aloud), all = VisitWord.all(h)
        // Also while the nest asks something: then there is one thing to decide, and nothing else to be touched.
        let alone: Bool = switch h.part { case .calling, .signs, .coming: true; default: h.asks || h.waits }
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
            if let d = h.doing { note("they do " + d.begun.wish.action) }; if h.nest == .begun || h.nest == .theirs { touch(.nest) }
            for e in h.eggs { note("egg " + e.childKey) }
        case .over(let why): note("over \(why)")
        }
    }
}
