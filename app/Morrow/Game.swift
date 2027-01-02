// The game on the screen: hands go in, requests go out to life, what life shows comes back, and a picture of it is drawn sixty times a second.
import LivingInGame
import MorrowCore
import Observation
import QuartzCore
import SwiftUI
import Synchronization
import UIKit

/// What Metal says when a picture is done and when it is seen. It says so on threads of its own, so it is put down here and fetched once a picture.
final class Mailbox: Sendable {
    struct Mail: Sendable { var seen: [Double] = [], onTheWay = 0, trouble: String? }
    private let mail = Mutex(Mail())
    var onTheWay: Int { mail.withLock { $0.onTheWay } }
    func sent() { mail.withLock { $0.onTheWay += 1 } }
    func done(_ trouble: String?) { mail.withLock { $0.onTheWay -= 1; if let trouble { $0.trouble = trouble } } }
    func seen(at t: Double) { mail.withLock { $0.seen.append(t) } }
    func fetch() -> Mail { mail.withLock { m in defer { m.seen = []; m.trouble = nil }; return m } }
}

@MainActor @Observable final class Game {
    /// What is written in the sky and at the lower edge.
    private(set) var line = Encounter.Line()
    private(set) var offers: [Word] = []
    /// The buttons at the lower edge, and how each of them is (Buttons.swift).
    private(set) var pushes: [Push] = []
    private(set) var ready = false
    /// Somebody is thinking of a name for it.
    private(set) var naming = false
    /// The paper hand that shows what one can do with an egg, if nobody has touched it for a while.
    private(set) var hint: Encounter.Shown?
    /// Of whom one has taken leave.
    private(set) var parted: [EntityID] = []
    private(set) var trouble: String?
    private(set) var country = "wind"
    /// What writing and pages go by: 0 day, .5 dusk or dawn, 1 night. The world itself goes from one to the next all the time.
    private(set) var hour = 0.0
    /// How far down on the screen its feet are, 0..1, for the pages: the country is lifted until it stands on the edge of the earth.
    private(set) var feet = 0.7
    /// It couldn't be written down. Said on the page of settings until it can again.
    private(set) var unsaved = false
    /// It may call, and the phone doesn't let it.
    private(set) var muted = false
    private(set) var seen = Seen(now: 0)
    /// Pictures for the pages, by what they show. Each is drawn between two pictures of the world.
    private(set) var pictures: [String: UIImage] = [:]
    /// Whoever this is about: the first of those who live where we are.
    /// Whom this is about: whoever was there first, or somebody whose egg is just being opened.
    /// Nobody is here: whoever stayed somewhere else.
    var being: Being? { let all = lives(in: country); return all.first { $0.id == scene?.who?.id } ?? all.first ?? lives(in: lived(in: seen)).first }
    /// Who of ours is in a country, and hasn't been taken leave of. And in which one whoever this is about lives.
    func lives(in id: String) -> [Being] { seen.there(id, home: home).beings.filter { !parted.contains($0.id) } }
    private func lived(in s: Seen) -> String { s.goesOn(in: country, parted: parted) }
    /// They are where one is.
    var isTogether: Bool { !lives(in: country).isEmpty }
    /// A friend comes to where the two are, and not while one is on the way into another country.
    var mayCall: Bool { isTogether && bound == nil }
    /// One can leave for another country now: an egg, somebody new, a goodbye and a visit hold one.
    var mayGo: Bool { bound == nil && !visit.isOn && scene?.mayLeave == true }
    /// On the way into another country.
    private(set) var leaving = false
    /// Where whoever isn't said to live elsewhere lives. For pictures everybody lives in the country they are taken in.
    private let home = Asked.value("country") ?? "wind"
    var soil: Soil { Soil(country, hour: hour) }
    /// Its colors, in the light and out of it.
    var colors: [(lit: Tint, dim: Tint)] { scene?.figure?.outer.colors ?? [] }
    /// How much of what is written in the sky has dark leaves behind it, in quarters: then there is more light round it.
    private(set) var dark = 0.0
    /// How far down the screen words reach, 0..1. The camera keeps dark leaves from there.
    var wordsReach = 0.2 { didSet { scene?.wordsReach = wordsReach } }
    /// Where the buttons begin, 0..1 from the top. Nothing that one can take is to lie behind them.
    var buttonsFrom = 1.0 { didSet { scene?.buttonsFrom = buttonsFrom } }
    /// Which page is open, if one is.
    var page: Page?
    var choices = Choices() { didSet { if choices != oldValue { apply() } } }
    /// A visit: whoever comes from a friend's phone (Visiting.swift).
    let visit = Visiting()

    @ObservationIgnored private var scene: Encounter?
    /// Over there, in that place, one will be: one is on the way. And one has gone somewhere by oneself, so nobody is fetched back to whoever stayed.
    @ObservationIgnored private var bound: String?
    @ObservationIgnored private var abroad = false
    /// The country where somebody is whom one has left there, for pictures of them. Made when the first one is asked for.
    private struct Far: Sendable { let scene: Encounter, renderer: Renderer }
    @ObservationIgnored private var far: (id: String, made: Task<Far, any Error>)?
    @ObservationIgnored private var renderer: Renderer?
    @ObservationIgnored private let bodies = Bodies()
    /// Pictures on nothing, for pages and hand: made when the first one is asked for.
    @ObservationIgnored private var stills: Stills?
    /// Somebody is being grown, beside the main thread.
    @ObservationIgnored private var growing = false
    @ObservationIgnored private let mailbox = Mailbox()
    @ObservationIgnored private var keeper: Keeper?
    @ObservationIgnored private var hands = Hands()
    @ObservationIgnored private var pace = Pace()
    @ObservationIgnored private var outbox: [Request] = []
    @ObservationIgnored private var talking = false
    @ObservationIgnored private var lived: Second = 0
    @ObservationIgnored private var last: CFTimeInterval?
    @ObservationIgnored private var lastSeen: CFTimeInterval?
    /// Always that hour, for pictures. Such a game neither reads nor writes what is saved.
    @ObservationIgnored private let fixed: Double?
    @ObservationIgnored private let rehearsal: Bool
    @ObservationIgnored private var daylight = Daylight(zone: TimeZone.current.identifier, offset: TimeZone.current.secondsFromGMT())
    /// Something said for a moment, in place of what there would be.
    @ObservationIgnored private var told: (line: Encounter.Line, until: Double)?
    /// Warnings that somebody has had before their eyes, and since when the one that is there now.
    @ObservationIgnored private var saw: [Being.Ailing] = []
    @ObservationIgnored private var seeing = 0
    /// When it is to be saved, and whether that is going on.
    @ObservationIgnored private var saveAt = 0.0
    @ObservationIgnored private var saving = false
    @ObservationIgnored private let sound = Sound()
    @ObservationIgnored private let feeling = Feeling()
    @ObservationIgnored private var second = (began: 0.0, came: 0, missed: 0)
    @ObservationIgnored private var wanted: [Shot] = []
    /// Bodies for pictures that are waited for, by the picture.
    @ObservationIgnored private var sitters: [String: Outer] = [:]
    @ObservationIgnored weak var view: StageView?

    init(hour: Double?, rehearsal: Bool) {
        fixed = hour; self.rehearsal = rehearsal
        do { renderer = try Renderer() } catch { trouble = "\(error)" }
    }
    /// Life never goes back. If somebody sets the clock back, the world waits until it has come round again.
    private var now: Second { Second(Date().timeIntervalSince1970) }
    private static var folder: URL { URL.applicationSupportDirectory.appending(path: "Saves") }

    /// Goes on from what was saved, or begins. Whoever lives there has lived all the time in between, so that comes first, beside the main thread.
    /// The very first thing anybody sees is an egg. What can't be gone on from has been put aside by then (`Saves.read`), and nobody is told.
    func begin() {
        guard keeper == nil, renderer != nil, !beginning else { return }
        beginning = true; let home = home, clock = now, who = Asked.value("as"), rehearsal = rehearsal, folder = Self.folder, light = sky, reach = wordsReach
        Task {
            do {
                // First what was saved, and the country.
                let (life, save, kept, l) = try await Task.detached(priority: .userInitiated) { () throws -> (any Life, Save?, Kept, Load) in
                    if let (save, life) = rehearsal ? nil : try Saves.read(in: folder, { ($0, try Lived(saved: Data($0.life))) }) { return (life, save, save.kept, Load(life.seen.goesOn(in: save.country, parted: save.kept.parted))) }
                    // There is an egg, and life has drawn in which country.
                    let life = Self.somebody(now: clock, rehearsal: rehearsal, as: who); return (life, nil, Kept(), Load(life.seen.goesOn(in: home, parted: [])))
                }.value
                let there = l.place.country.id; func empty() -> Encounter { Encounter(World(l.place, hour: light), Seen(now: clock), kept: kept) }
                // After a long time there is the country at once, and whoever lives there comes into it as soon as all of that time has been lived.
                let long = clock - life.seen.now > Self.long; if long { try renderer?.go(to: l); country = there; scene = empty(); scene?.wordsReach = reach; hour = Self.near(light); ready = true }
                let (k, s, e) = await Task.detached(priority: .userInitiated) { () async -> (Keeper, Seen, Encounter?) in
                    let k = Keeper(life, waiting: save?.waiting ?? [], friends: save?.friends ?? []), s = await k.catchUp(until: max(clock, life.seen.now))
                    return (k, s, long ? nil : await Self.meet(s.there(there, home: home), by: k, in: World(l.place, hour: light), kept: kept, reach: reach))
                }.value
                country = there
                if let save { choices = save.choices; Self.tell("went on after \(clock - save.written) seconds") } else { Self.tell("began") }
                keeper = k; seen = s; lived = s.now; parted = kept.parted; if !away { outbox.append(.comes(at: now)) } // whoever has left again meanwhile comes when they are back
                if let e { try renderer?.go(to: l); scene = e } else { scene?.tell(s.there(there, home: home)); grow() }
                hour = Self.near(sky); saveAt = CACurrentMediaTime() + 1
                ready = true; apply(); if !rehearsal { Outward.here(); Task { muted = await Outward.denied() } }; visit.everything = { [weak self] in self.map { $0.choices.allWords || UIAccessibility.isSwitchControlRunning } ?? false }; if !rehearsal { visit.lives(by: k) { [weak self] in guard let self else { return false }; await self.save(); return !self.unsaved } }; visit.begin(being)
            } catch { beginning = false; trouble = "\(error)" }
        }
    }
    /// Seconds after which one sees the country first, before all that has happened in them has been lived.
    private nonisolated static let long: Second = 6 * 3600
    /// Whoever lives here from now on. Only for pictures in the simulator somebody stands in, who does the same each time.
    private nonisolated static func somebody(now: Second, rehearsal: Bool, as who: String?) -> any Life {
        #if targetEnvironment(simulator)
        if rehearsal { return who.map { StandIn(now: now, as: $0) } ?? StandIn(now: now) }
        #endif
        return Lived(now: now)
    }
    /// Whoever is there has their body before the first picture.
    private nonisolated static func meet(_ s: Seen, by k: Keeper, in world: World, kept: Kept, reach: Double) async -> Encounter {
        var e = Encounter(world, s, kept: kept); e.wordsReach = reach; for n in e.needs { if let f = await k.form(of: n.id) { e.grown(Outer(f, few: n.few, hatches: n.hatches, lies: n.lies), for: n.id) } }; return e
    }
    /// Nobody is here any more of whom one hasn't taken leave, and there is somebody elsewhere: the next egg, as a rule.
    /// But whoever has gone somewhere by themselves may be alone there.
    private func follow() {
        guard bound == nil, let scene else { return }; let next = seen.goesOn(in: country, parted: scene.kept.parted); if isTogether { abroad = false }
        if next != country, !abroad { travel(to: next, itself: false) }
    }
    /// Goes to another country, whoever lives there. One walks out of this one while the other is made, and comes in over there (Beyond.swift).
    func go(to id: String) { if mayGo { travel(to: id, itself: true) } }
    private func travel(to id: String, itself: Bool) {
        guard id != country, bound == nil, !visit.isOn, let keeper, scene != nil, Elsewhere.all.contains(where: { $0.id == id && $0.isThere }) else { return }
        let from = country, home = home, light = sky, reach = wordsReach, walking = !(choices.calm || UIAccessibility.isReduceMotionEnabled), place = lives(in: id).first?.place ?? Ring.entrance(id, from: from)
        bound = place; if itself { abroad = true; outbox += scene!.leaves(to: id, place: place, now: now, walking: walking) }
        Task {
            let made = Task.detached(priority: .userInitiated) { Load(id) }
            while scene?.isSettingOut == true { try? await Task.sleep(for: .milliseconds(40)) }
            leaving = true; let l = await made.value, kept = scene?.kept ?? Kept(), there = seen.there(id, home: home)
            var e = await Task.detached(priority: .userInitiated) { await Self.meet(there, by: keeper, in: World(l.place, hour: light), kept: kept, reach: reach) }.value; try? await Task.sleep(for: .milliseconds(450)) // as long as the veil takes to close
            do { try renderer?.go(to: l); if itself { e.arrives(from: from, walking: walking) }; if let h = scene?.hears { e.goesOn(after: h) }; country = id; scene = e; scene?.tell(seen.there(id, home: home)); far = nil; grow(); pictures = pictures.filter { $0.key.hasPrefix("gift") || $0.key.hasPrefix("look") || $0.key.hasPrefix("body") }; saveAt = CACurrentMediaTime() + 1; apply(); stand(); tellWords() } catch { trouble = "\(error)"; scene?.stays() }
            leaving = false; bound = nil
        }
    }
    @ObservationIgnored private var beginning = false
    /// How light it is outside now.
    private var sky: Double { fixed ?? daylight.hour(now) }
    private static func near(_ h: Double) -> Double { h < 0.3 ? 0 : h < 0.75 ? 0.5 : 1 }
    /// How light it was then, for a picture of that day.
    func light(at s: Second) -> Double { Self.near(daylight.hour(s)) }
    private func apply() {
        scene?.buttonsFrom = buttonsFrom; scene?.world.calm = choices.calm || UIAccessibility.isReduceMotionEnabled; sound.play(choices.sound && ready && !away); saveAt = min(saveAt, CACurrentMediaTime() + 2); tellWords()
    }
    private func stand() { if let f = scene?.feet, abs(f - feet) > 0.008 { feet = f }; let d = ((scene?.behindWords ?? 0) * 4).rounded(.up) / 4; if d != dark { dark = d } }

    // Bodies.

    /// Somebody has come, or has grown: their new body is made beside the main thread, and they go on in it between two pictures.
    private func grow() {
        guard !growing, let keeper, let n = scene?.needs.first else { return }
        growing = true; let guest = visit.form(of: n.id)
        Task {
            let form = if let guest { guest } else { await keeper.form(of: n.id) }; guard let form else { growing = false; return }
            let o = await Task.detached(priority: .userInitiated) { Outer(form, few: n.few, hatches: n.hatches, lies: n.lies) }.value; scene?.grown(o, for: n.id); growing = false; grow()
        }
    }

    // Hands.

    func down(_ t: Hands.Touch, at time: Double, in size: CGSize) { if choices.touch { feeling.ready() }; guard let s = scene else { return }; let d = hands.down(t, at: time, under: s.under(t.x / size.width, t.y / size.height, finger: 26 / size.height)); point(t, size); act(d); if hands.fingerCount == 1 { egg(.down(t.x / size.width, t.y / size.height)) } else { egg(.up) } }
    func moved(_ t: Hands.Touch, at time: Double) { if let s = view?.bounds.size { point(t, s) }; act(hands.moved(t, at: time)); if hands.fingerCount == 1, let s = view?.bounds.size, s.height > 0 { egg(.moved(t.x / s.width, t.y / s.height)) } }
    func up(_ id: Int, at time: Double, height: Double) { egg(.up); act(hands.up(id, at: time, height: height)); if hands.quiet { scene?.pointsNowhere() } }
    func taken() { egg(.up); act(hands.taken()); scene?.pointsNowhere() }
    /// Where the finger is, for whoever feels it there.
    private func point(_ t: Hands.Touch, _ s: CGSize) { if s.height > 0 { scene?.point(t.x / s.width, t.y / s.height) } }
    /// An egg answers the finger itself, at once, before anybody knows what that is going to be (Eggs.swift).
    private func egg(_ f: OnEgg) { guard scene?.egg(f) == true else { return }; feel(); guard case .down = f else { return }; if let r = scene?.asks(now: now) { outbox += r }; saveAt = min(saveAt, CACurrentMediaTime() + 2); tellWords() }

    /// A word at the lower edge, or from VoiceOver, which reaches all of them.
    func say(_ w: Word) {
        switch w {
        case .give, .back: break // what there is to give lies in the world, or has a button of its own
        case .gift(let g) where g == .fruit || g == .cheese: falls(g)
        case .nameIt: naming = true
        case .days: withAnimation(.spring(response: 0.5, dampingFraction: 0.88)) { page = .days }
        default: if let d = w.deed() { act([d]) }
        }
        tellWords()
    }
    /// One of the buttons. What is out there already jumps once, and where nothing would come of it, whoever is asked shows that themselves.
    func push(_ p: Push) {
        switch (p.what, p.state) {
        case (.feed, .out): scene?.hops(p.food)
        case (.play, .out): scene?.hops(.ball)
        case (_, .out): break
        case (_, .no): if let s = scene { outbox += s.asksInVain(p, now: now) }
        case (.call, _): say(.call)
        case (.feed, _): say(.gift(p.food))
        case (.play, _): say(.gift(.ball))
        case (.help(let g), _): say(.gift(g))
        case (.word(let w), _): say(w)
        }
    }
    private func falls(_ g: Gift) { guard let r = scene?.falls(g, now: now) else { return }; outbox += r; feel() }
    /// A finger is on a button. Nothing is felt of one that nothing would come of.
    func pressed(_ i: Impact?) { if choices.touch, let i { feeling.ready(); feeling.feel(.met(i)) } }
    private func act(_ deeds: [Deed]) {
        guard !deeds.isEmpty, scene != nil else { return }
        for d in deeds { outbox += scene!.act(d, now: now); visit.did(d) }; if let id = scene?.setsOutFor() { go(to: id) }
        feel(); tellWords()
    }
    /// It is called that from now on, or somebody will think of a name later.
    func named(_ n: String?) {
        naming = false; scene?.met(); if let n { call(it: n); scene?.isNamed(); if !rehearsal, choices.mayCall { Task { muted = await !Outward.ask() } }; told = (Encounter.Line(name: n, aloud: Pages.words.aloud("name.done", n)), CACurrentMediaTime() + 3.2); saveAt = min(saveAt, CACurrentMediaTime() + 1) }; tellWords()
    }
    func rename() { withAnimation(.spring(response: 0.42, dampingFraction: 0.95)) { page = nil }; naming = true }
    /// At each letter of its name it listens.
    func listens() { scene?.listens() }
    private func feel() { guard let f = scene?.felt() else { return }; if choices.touch, page == nil { for x in f { feeling.feel(x) } } }
    func call(it name: String) {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines); guard !n.isEmpty, let b = being else { return }
        outbox.append(.name(String(n.prefix(24)), for: b.id, at: now))
    }

    // Life, beside the main thread. One talk at a time, so that what was asked first arrives first.

    private func talk() {
        let waits = scene?.waits == true; guard !talking, let keeper, !outbox.isEmpty || now > lived || waits else { return }
        talking = true; let letters = outbox, until = now; outbox = []; if !letters.isEmpty { saveAt = min(saveAt, CACurrentMediaTime() + 2) }
        Task {
            for r in letters { await keeper.ask(r) }
            let s = await keeper.catchUp(until: keeper.soon(until, waits: waits)); for r in await keeper.lost { print("LOST, and that must never be: \(r)") }; lived = until; talking = false; seen = s; scene?.tell(s.there(country, home: home)); if let r = scene?.asks(now: now) { outbox += r }; grow(); feel(); tellWords(); follow()
        }
    }

    // Saving, on the keeper's own thread: soon after anything was asked for, once a minute, and before the app goes away.

    private func save() async {
        guard let keeper, !rehearsal else { return }
        saveAt = CACurrentMediaTime() + 60; do { try await keeper.save(in: Self.folder, country: country, choices: choices, kept: scene?.kept ?? Kept()); if unsaved { unsaved = false } } catch { print("not saved: \(error)"); unsaved = true; saveAt = CACurrentMediaTime() + 10 }
    }
    /// The phone needs memory: what can be made again is let go, and what can't is written down.
    func scarce() { far = nil; if page == nil { pictures = [:]; stills = nil }; Task { await save() } }

    // A picture.

    func tick(_ time: CFTimeInterval, _ layer: CAMetalLayer) {
        guard scene != nil, let renderer, layer.drawableSize.width > 0 else { return }
        count(time); act(hands.wait(until: time)); if let r = scene?.asks(now: now) { outbox += r }; talk()
        guard mailbox.onTheWay < Renderer.atOnce else { return } // the GPU isn't done: this picture is left out
        // Late pictures don't make the world slower: it is lived in several steps then. Only a long gap is left out.
        let gone = min(max(time - (last ?? time - 1 / 60), 1 / 240), 0.5), steps = Int((gone * 20).rounded(.up)); last = time
        do {
            if !wanted.isEmpty { try take(wanted.removeFirst(), renderer) }
            guard var s = scene else { return }
            scene = nil // taken out, not copied: two of them would mean copying all footprints in every picture
            for _ in 0..<steps { visit.step(gone / Double(steps), &s); s.step(gone / Double(steps)) }; defer { feel() } // somebody knocks from the inside, or a heart beats
            let p = s.picture(layer.drawableSize.width / layer.drawableSize.height); scene = s; sound.tell(s.hears); if s.shown != hint { hint = s.shown }
            guard let drawable = layer.nextDrawable() else { return }
            let commands = try renderer.draw(p, try bodies.things(s.parts, renderer.creatures) + visit.things(renderer.creatures, s), to: drawable.texture), box = mailbox; if visit.news() { grow(); tellWords() }
            commands.addCompletedHandler { @Sendable c in box.done(c.status == .completed ? nil : c.error.map { "\($0)" }) }
            #if !targetEnvironment(simulator)
            drawable.addPresentedHandler { @Sendable d in box.seen(at: d.presentedTime) }
            #endif
            box.sent(); commands.present(drawable); commands.commit()
        } catch { trouble = "\(error)" }
    }

    /// Life may only count a warning as seen if it has really been before somebody's eyes: its line in the sky, and the app in front, for two seconds.
    private func witness() {
        guard isTogether, let b = being, page == nil, !naming, !away else { seeing = 0; return }
        let new = b.ails.filter { a in !a.seen && !saw.contains { $0.illness == a.illness && $0.since == a.since } }; if new.isEmpty { seeing = 0; return }
        seeing += 1; if seeing > 2 { for a in new { outbox.append(.saw(a, of: b.id, at: now)) }; saw += new; seeing = 0 }
    }

    /// Once a second: is the phone warm, or late?
    private func count(_ time: CFTimeInterval) {
        let m = mailbox.fetch(); if let t = m.trouble { print("the graphics chip: \(t)") }
        for t in m.seen.sorted() where t > 0 {
            if let l = lastSeen, t > l { second.came += 1; second.missed += max(0, Int(((t - l) * Double(pace.rate)).rounded()) - 1) }
            lastSeen = max(lastSeen ?? t, t)
        }
        guard time - second.began >= 1 else { return }
        let all = second.came + second.missed, was = pace; if all > 10 { pace.second(Self.warmth, saving: ProcessInfo.processInfo.isLowPowerModeEnabled, kept: Double(second.came) / Double(all)) }
        second = (time, 0, 0); if pace != was { view?.apply(pace) }
        let light = sky; scene?.world.wantedHour = light; if Self.near(light) != hour { hour = Self.near(light) }; stand(); witness(); if told != nil { tellWords() } else { tellButtons() }
        if time >= saveAt, !saving { saving = true; Task { await save(); saving = false } }
    }
    private static var warmth: Warmth {
        switch ProcessInfo.processInfo.thermalState { case .nominal: .cool; case .fair: .warm; case .serious: .hot; case .critical: .tooHot; @unknown default: .tooHot }
    }
    /// Only what has changed, so that nothing is laid out again for nothing.
    private func tellButtons() {
        guard let s = scene else { return }
        // On a visit nobody has to be called, and until somebody is here only the visit's own words are there.
        let all = choices.allWords || UIAccessibility.isSwitchControlRunning, p = !visit.isAlone ? s.buttons(all: all).filter { !visit.isOn || all || [.feed, .play].contains($0.what) || $0.isHelp } : []; if p != pushes { pushes = p }
    }
    private func tellWords() {
        guard let s = scene else { return }
        var l = s.line; if let t = told { if CACurrentMediaTime() < t.until { l = t.line } else { told = nil } }
        if lived > now + 120, l.says.isEmpty { l.says = Pages.words.one("waits"); l.aloud += " " + l.says }; if let v = visit.line { if v.says.isEmpty, !l.says.isEmpty { l.aloud += " " + v.aloud } else { l = v } } // that something is wrong goes before the names
        if l != line { line = l }; if s.kept.parted != parted { parted = s.kept.parted; saveAt = min(saveAt, CACurrentMediaTime() + 1) }
        let all = choices.allWords || UIAccessibility.isSwitchControlRunning, o = !visit.isAlone ? s.offers(all: all) : []; if o != offers { offers = o }
        view?.speak(l.spoken, s.buttons(all: true).compactMap { p in if case .word(let w) = p.what { (w, p.aloud(in: country)) } else { nil } } + (visit.isOn ? [] : s.spots.map { (.tap($0), Words.all.aloud(.tap($0), in: country)) })); tellButtons()
    }

    /// The app goes away, and perhaps for good: everything is asked and written down before the phone lets it sleep.
    func left() {
        guard !away else { return }
        away = true; taken(); view?.pause(true); sound.play(false)
        let job = UIApplication.shared.beginBackgroundTask(expirationHandler: nil), letters = outbox + (keeper == nil ? [] : [.goes(at: now)]), until = now; outbox = []
        Task { if let keeper { for r in letters { await keeper.ask(r) }; seen = await keeper.catchUp(until: until); lived = max(lived, until); scene?.tell(seen.there(country, home: home)); await save(); await outward(keeper) }; UIApplication.shared.endBackgroundTask(job) }
    }
    /// For the widget, and for what can't wait: how the next days go if nobody comes.
    private func outward(_ keeper: Keeper) async {
        guard !rehearsal, away, let renderer, let scene else { return }
        let where_ = seen.goesOn(in: country, parted: scene.kept.parted), ahead = await keeper.ahead().map { $0.there(where_, home: home) }, kept = scene.kept, light = daylight, calls = choices.mayCall ? Outside.calls(ahead, parted: kept.parted, awaited: kept.awaited, offset: { TimeZone.current.secondsFromGMT(for: Date(timeIntervalSince1970: Double($0))) }) : []
        guard away else { return }; Outward.call(calls, now: now); let out = Outside(ahead, parted: kept.parted, awaited: kept.awaited, country: where_) { Self.near(light.hour($0)) }
        if where_ == country { Outward.leave(out, of: scene, renderer); self.scene?.world.shadeIsGone(); return }
        far = nil; if let f = try? await there(where_) { if away { Outward.leave(out, of: f.scene, f.renderer) } } else { print("nothing for the widget from \(where_)") }
    }
    @ObservationIgnored private var away = false
    func back() {
        daylight = Daylight(zone: TimeZone.current.identifier, offset: TimeZone.current.secondsFromGMT()); if keeper != nil, away { outbox.append(.comes(at: now, in: bound ?? scene?.standsAlone)); if !rehearsal { Outward.here(); Task { muted = await Outward.denied() } } }; away = false; sound.play(choices.sound && ready); _ = mailbox.fetch(); last = nil; lastSeen = nil; second = (CACurrentMediaTime(), 0, 0); view?.pause(false)
    }

    // Pictures for the pages.

    struct Shot: Equatable {
        enum What: Equatable { case doing(String?, String), alone(String), gift(Gift), somebody(asleep: Bool), country(String) }
        let key: String, what: What, hour: Double, wide: Int, high: Int
        /// Whose body is in it, and from when: nil is how they look now.
        var of: EntityID?, at: Second?
        /// Its place only stands for one: it is wherever they live.
        var anywhere = false
        /// A day of it, as it was then.
        static func day(_ e: Being.Experience, of b: Being, hour: Double) -> Shot { Shot(key: "day \(e.at) \(e.event)", what: .doing(e.event.hasPrefix("Action_") ? e.event : nil, e.place), hour: hour, wide: 966, high: 657, of: b.id, at: e.at) }
        /// What it keeps close: a place when there is the light that goes with it, or you, whom it looks at.
        static func close(_ c: Being.Close, hour: Double) -> Shot {
            let h = c.when == "State_Tiredness" ? 0.5 : hour, place = c.what.hasPrefix("PlaceKind_") ? c.what : c.what == "ThingKind_Blanket" ? "PlaceKind_Den" : "PlaceKind_Clearing"
            return Shot(key: "close \(c.what) \(h)", what: c.what == Being.Close.you ? .doing("Action_RunToMeet", place) : .alone(place), hour: h, wide: 564, high: 516, anywhere: !c.what.hasPrefix("PlaceKind_"))
        }
        static func place(hour: Double) -> Shot { Shot(key: "here \(hour)", what: .alone("PlaceKind_Clearing"), hour: hour, wide: 492, high: 456) }
        static func country(_ id: String) -> Shot { Shot(key: "country \(id)", what: .country(id), hour: 0.5, wide: 492, high: 456) }
        static func gift(_ g: Gift) -> Shot { Shot(key: "gift \(g.rawValue)", what: .gift(g), hour: 0, wide: 276, high: 276) }
        /// Somebody by themselves, as they are now; whoever has died lies curled up. Or as they were.
        static func body(_ id: EntityID, died: Bool = false, now: Second) -> Shot { Shot(key: "body \(id) \(now / 86400)", what: .somebody(asleep: died), hour: 0, wide: 420, high: 420, of: id) }
        static func look(_ l: Being.Look, of b: Being) -> Shot { Shot(key: "look \(b.id) \(l.at)", what: .somebody(asleep: false), hour: 0, wide: 240, high: 240, of: b.id, at: l.at) }
    }
    func want(_ s: Shot) { if pictures[s.key] == nil, !wanted.contains(s) { wanted.append(s) } }
    /// One of them, if everything for it is there. What has to be made first is made beside the main thread, and then it is asked for again.
    private func take(_ s: Shot, _ renderer: Renderer) throws {
        guard let scene, let keeper, pictures[s.key] == nil else { return }
        if let id = s.of, sitters[s.key] == nil {
            Task { if let f = await keeper.form(of: id, at: s.at) { sitters[s.key] = await Task.detached(priority: .utility) { Outer(f) }.value; wanted.append(s) } }; return
        }
        let body = sitters.removeValue(forKey: s.key); func still() throws -> Stills { if stills == nil { stills = try Stills(renderer.device) }; return stills! }
        func country(_ action: String?, _ place: String, alone: Bool) throws -> CGImage {
            let (p, parts) = scene.portrait(action, place: place, hour: s.hour, aspect: Double(s.wide) / Double(s.high), body: body, alone: alone); defer { self.scene?.world.shadeIsGone() }; return try renderer.image(p, try Bodies().things(parts, renderer.creatures), width: s.wide, height: s.high)
        }
        if let id = elsewhere(s) { Task { do { pictures[s.key] = UIImage(cgImage: try await picture(s, in: id, body)) } catch { print("no picture in \(id): \(error)") } }; return }
        let image: CGImage
        switch s.what {
        case .doing(let a, let place): image = try country(a, place, alone: false)
        case .alone(let place): image = try country(nil, place, alone: true)
        case .gift(let g): image = try still().picture(ofGift: g.kind, size: s.wide)
        case .somebody(let asleep): guard let body else { return }; image = try still().portrait(body, asleep: asleep, size: s.wide)
        case .country(let id): look(into: id, s); return
        }
        pictures[s.key] = UIImage(cgImage: image)
    }
    /// In which other country that is to be drawn, if it is: what took place there, and where somebody is whom one has left there. In rehearsals all countries share the names of one.
    private func elsewhere(_ s: Shot) -> String? {
        let place: String; switch s.what { case .doing(_, let p): place = p; case .alone(let p): if s.key.hasPrefix("here") { return nil }; place = p; default: return nil }
        if !rehearsal, !s.anywhere, let id = Ring.country(of: place) { return id == country ? nil : id }; let id = lived(in: seen); return isTogether || id == country ? nil : id
    }
    private func picture(_ s: Shot, in id: String, _ body: Outer?) async throws -> CGImage {
        let f = try await there(id); var action: String?, place = "PlaceKind_Clearing", alone = true; switch s.what { case .doing(let a, let p): action = a; place = p; alone = false; case .alone(let p): place = p; default: break }
        let (p, parts) = f.scene.portrait(action, place: place, hour: s.hour, aspect: Double(s.wide) / Double(s.high), body: body, alone: alone); return try f.renderer.image(p, try Bodies().things(parts, f.renderer.creatures), width: s.wide, height: s.high)
    }
    /// Another country with whoever this is about in it, and a renderer for it. There is one at a time.
    private func there(_ id: String) async throws -> Far {
        if let far, far.id == id { return try await far.made.value }; guard let keeper, let kept = scene?.kept else { throw CancellationError() }
        var s = seen.there(id, home: home); if s.beings.isEmpty, var b = being { b.place = Ring.entrance(id, from: country); b.activity = nil; s.beings = [b] }; let light = sky, reach = wordsReach, shows = s
        let made = Task { () async throws -> Far in
            let (l, e) = await Task.detached(priority: .utility) { let l = Load(id); return (l, await Self.meet(shows, by: keeper, in: World(l.place, hour: light), kept: kept, reach: reach)) }.value; let r = try Renderer(); try r.go(to: l); return Far(scene: e, renderer: r)
        }
        far = (id, made); return try await made.value
    }
    /// A country where one isn't. It gets a renderer of its own for that one picture, so that nothing of it is in the way here.
    private func look(into id: String, _ s: Shot) {
        Task {
            let (l, seen) = await Task.detached(priority: .utility) { () -> (Load, Picture) in let l = Load(id); var w = World(l.place, hour: s.hour); return (l, w.still(Double(s.wide) / Double(s.high))) }.value
            do { let r = try Renderer(); try r.go(to: l); pictures[s.key] = UIImage(cgImage: try r.image(seen, width: s.wide, height: s.high)) } catch { print("no picture of \(id): \(error)") }
        }
    }

    // For the workflow: pictures that can be compared with the web version (`-moments`), after which the app ends.

    /// At once, and not when a buffer is full, so that it is there even if the app falls over.
    private static func tell(_ s: String) { FileHandle.standardOutput.write(Data((s + "\n").utf8)) }
    static func takeMoments() async {
        let to = URL.documentsDirectory.appending(path: "moments")
        do {
            try FileManager.default.createDirectory(at: to, withIntermediateDirectories: true)
            let renderer = try Renderer(), width = 1179; var load: Load?
            for m in Moment.every {
                if load?.place.country.id != m.country { let id = m.country, l = await Task.detached { Load(id) }.value; try renderer.go(to: l); load = l }
                guard let load else { continue }
                var w = World(load.place, m); let p = w.picture(m.aspect), image = try renderer.image(p, width: width, height: Int((Double(width) / m.aspect).rounded()))
                guard let png = UIImage(cgImage: image).pngData() else { throw Renderer.Trouble("no png") }
                try png.write(to: to.appending(path: m.name + ".png")); tell("moment \(m.name)")
            }
            tell("moments done"); exit(0)
        } catch { tell("moments failed: \(error)"); exit(1) }
    }
}
