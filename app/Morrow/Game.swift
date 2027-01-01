// The game on the screen: hands go in, requests go out to life, what life shows comes back, and a picture of it is drawn sixty times a second.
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
    private(set) var shown = true
    private(set) var ready = false
    /// Somebody is thinking of a name for it.
    private(set) var naming = false
    /// The light round a hand that holds an egg, where on the screen and how much of it.
    private(set) var glow = SIMD3<Double>.zero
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
    private(set) var seen = Seen(now: 0)
    /// Pictures for the pages, by what they show. Each is drawn between two pictures of the world.
    private(set) var pictures: [String: UIImage] = [:]
    /// Whoever this is about.
    var being: Being? { seen.beings.first { !parted.contains($0.id) } }
    var soil: Soil { Soil(country, hour: hour) }
    /// Its colors, in the light and out of it.
    var colors: [(lit: Tint, dim: Tint)] { scene?.figure.colors ?? [] }
    /// Which page is open, if one is.
    var page: Page? { didSet { if page != oldValue { touchedNow() } } }
    var choices = Choices() { didSet { if choices != oldValue { apply() } } }
    /// A visit: whoever comes from a friend's phone (Visiting.swift).
    let visit = Visiting()

    @ObservationIgnored private var scene: Encounter?
    @ObservationIgnored private var renderer: Renderer?
    @ObservationIgnored private let mailbox = Mailbox()
    @ObservationIgnored private var keeper: Keeper?
    @ObservationIgnored private var hands = Hands()
    @ObservationIgnored private var pace = Pace()
    @ObservationIgnored private var outbox: [Request] = []
    @ObservationIgnored private var talking = false
    @ObservationIgnored private var lived: Second = 0
    @ObservationIgnored private var last: CFTimeInterval?
    @ObservationIgnored private var lastSeen: CFTimeInterval?
    @ObservationIgnored private var quietSince = CACurrentMediaTime()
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
    @ObservationIgnored weak var view: StageView?

    init(hour: Double?, rehearsal: Bool) {
        fixed = hour; self.rehearsal = rehearsal
        do { renderer = try Renderer() } catch { trouble = "\(error)" }
    }
    /// Life never goes back. If somebody sets the clock back, the world waits until it has come round again.
    private var now: Second { Second(Date().timeIntervalSince1970) }
    private static var folder: URL { URL.applicationSupportDirectory.appending(path: "Saves") }

    /// Goes on from what was saved, or begins. Whoever lives there has lived all the time in between, so that comes first, beside the main thread.
    func begin() {
        guard keeper == nil, renderer != nil, !beginning else { return }
        beginning = true; let clock = now, who = Asked.value("as"), rehearsal = rehearsal, folder = Self.folder
        Task {
            do {
                let (k, s, save, l) = try await Task.detached(priority: .userInitiated) { () async throws -> (Keeper, Seen, Save?, Load) in
                    let found = rehearsal ? nil : try Saves.read(in: folder) { ($0, try StandIn(saved: Data($0.life))) }, life = found?.1 ?? (who.map { StandIn(now: clock, as: $0) } ?? StandIn(now: clock))
                    let k = Keeper(life, waiting: found?.0.waiting ?? []), s = await k.live(until: max(clock, life.seen.now)); return (k, s, found?.0, Load(found?.0.country ?? "wind"))
                }.value
                if let save { country = save.country; choices = save.choices; Self.tell("went on after \(clock - save.written) seconds") } else { Self.tell("began") }
                try renderer?.go(to: l); keeper = k; seen = s; lived = s.now; parted = save?.kept.parted ?? []; outbox.append(.comes(at: now))
                scene = Encounter(World(l.place, hour: sky), s, kept: save?.kept ?? Kept()); hour = Self.near(sky); saveAt = CACurrentMediaTime() + 1
                ready = true; apply(); quietSince = CACurrentMediaTime() + 3; visit.begin(being, folder: rehearsal ? nil : folder)
            } catch { beginning = false; trouble = error is Save.Trouble || error is DecodingError ? "What was saved here can\u{2019}t be read. Nothing has been deleted." : "\(error)" }
        }
    }
    @ObservationIgnored private var beginning = false
    /// How light it is outside now.
    private var sky: Double { fixed ?? daylight.hour(now) }
    private static func near(_ h: Double) -> Double { h < 0.3 ? 0 : h < 0.75 ? 0.5 : 1 }
    /// How light it was then, for a picture of that day.
    func light(at s: Second) -> Double { Self.near(daylight.hour(s)) }
    private func apply() {
        scene?.world.calm = choices.calm || UIAccessibility.isReduceMotionEnabled; sound.play(choices.sound && ready && !away); saveAt = min(saveAt, CACurrentMediaTime() + 2); tellWords()
    }
    private func stand() { if let f = scene?.feet, abs(f - feet) > 0.008 { feet = f } }

    // Hands.

    /// Somebody is there: the words come back, and stay for a while.
    func touchedNow() { quietSince = max(quietSince, CACurrentMediaTime()); if !shown { shown = true } }

    func down(_ t: Hands.Touch, at time: Double, in size: CGSize) { touchedNow(); if choices.touch { feeling.ready() }; guard let s = scene else { return }; act(hands.down(t, at: time, under: s.under(t.x / size.width, t.y / size.height, finger: 26 / size.height))) }
    func moved(_ t: Hands.Touch, at time: Double) { touchedNow(); act(hands.moved(t, at: time)) }
    func up(_ id: Int, at time: Double, height: Double) { act(hands.up(id, at: time, height: height)) }
    func taken() { act(hands.taken()) }

    /// A word at the lower edge, or from VoiceOver, which reaches all of them.
    func say(_ w: Word) {
        touchedNow()
        switch w {
        case .give: scene?.open(true)
        case .back: scene?.open(false)
        case .nameIt: naming = true
        case .days: withAnimation(.spring(response: 0.5, dampingFraction: 0.88)) { page = .days }
        default: if let d = w.deed() { act([d]) }
        }
        tellWords()
    }
    private func act(_ deeds: [Deed]) {
        guard !deeds.isEmpty, scene != nil else { return }
        for d in deeds { outbox += scene!.act(d, now: now); visit.did(d) }
        feel(); tellWords()
    }
    /// It is called that from now on, or somebody will think of a name later.
    func named(_ n: String?) {
        naming = false; scene?.met(); if let n { call(it: n); let t = Pages.words; told = (Encounter.Line(says: t.one("name.done", n), small: t["name.done"].last ?? ""), CACurrentMediaTime() + 3.2); saveAt = min(saveAt, CACurrentMediaTime() + 1) }; touchedNow(); tellWords()
    }
    func rename() { withAnimation(.spring(response: 0.42, dampingFraction: 0.95)) { page = nil }; naming = true }
    /// While somebody writes its name it looks up.
    func listens() { touchedNow() }
    private func feel() { guard let f = scene?.felt() else { return }; if choices.touch, page == nil { for x in f { feeling.feel(x) } } }
    func call(it name: String) {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines); guard !n.isEmpty, let b = seen.beings.first else { return }
        outbox.append(.name(String(n.prefix(24)), for: b.id, at: now))
    }

    // Life, beside the main thread. One talk at a time, so that what was asked first arrives first.

    private func talk() {
        guard !talking, let keeper, !outbox.isEmpty || now > lived else { return }
        talking = true; let letters = outbox, until = now; outbox = []; if !letters.isEmpty { saveAt = min(saveAt, CACurrentMediaTime() + 2) }
        Task {
            for r in letters { await keeper.ask(r) }
            let s = await keeper.live(until: until); for r in await keeper.lost { print("LOST, and that must never be: \(r)") }; lived = until; talking = false; seen = s; scene?.tell(s); feel(); tellWords()
        }
    }

    // Saving, on the keeper's own thread: soon after anything was asked for, once a minute, and before the app goes away.

    private func save() async {
        guard let keeper, !rehearsal else { return }
        saveAt = CACurrentMediaTime() + 60; do { try await keeper.save(in: Self.folder, country: country, choices: choices, kept: scene?.kept ?? Kept()); if unsaved { unsaved = false } } catch { print("not saved: \(error)"); unsaved = true; saveAt = CACurrentMediaTime() + 10 }
    }
    /// The phone needs memory: what can be made again is let go, and what can't is written down.
    func scarce() { if page == nil { pictures = [:] }; Task { await save() } }

    // A picture.

    func tick(_ time: CFTimeInterval, _ layer: CAMetalLayer) {
        guard scene != nil, let renderer, layer.drawableSize.width > 0 else { return }
        count(time); act(hands.wait(until: time)); talk()
        guard mailbox.onTheWay < Renderer.atOnce else { return } // the GPU isn't done: this picture is left out
        // Late pictures don't make the world slower: it is lived in several steps then. Only a long gap is left out.
        let gone = min(max(time - (last ?? time - 1 / 60), 1 / 240), 0.5), steps = Int((gone * 20).rounded(.up)); last = time
        do {
            if !wanted.isEmpty { try take(wanted.removeFirst(), renderer) }
            guard var s = scene else { return }
            scene = nil // taken out, not copied: two of them would mean copying all footprints in every picture
            for _ in 0..<steps { visit.step(gone / Double(steps), &s); s.step(gone / Double(steps)) }
            let p = s.picture(layer.drawableSize.width / layer.drawableSize.height); scene = s; sound.tell(s.heard); shine(s)
            guard let drawable = layer.nextDrawable() else { return }
            let commands = try renderer.draw(p, visit.things(renderer.creatures, s), to: drawable.texture), box = mailbox; if visit.news() { tellWords() }
            commands.addCompletedHandler { @Sendable c in box.done(c.status == .completed ? nil : c.error.map { "\($0)" }) }
            #if !targetEnvironment(simulator)
            drawable.addPresentedHandler { @Sendable d in box.seen(at: d.presentedTime) }
            #endif
            box.sent(); commands.present(drawable); commands.commit()
        } catch { trouble = "\(error)" }
    }

    private func shine(_ s: Encounter) { let g = s.glow.map { SIMD3($0.x, $0.y, $0.much) } ?? .zero; if abs(g.z - glow.z) > 0.004 || (g.z > 0 && abs(g.x - glow.x) + abs(g.y - glow.y) > 0.003) { glow = g } }
    /// Life may only count a warning as seen if it has really been before somebody's eyes: its words in the sky, and the app in front, for two seconds.
    private func witness() {
        guard let b = being, page == nil, !naming, shown, !away else { seeing = 0; return }
        let new = b.ails.filter { a in !a.seen && !saw.contains { $0.illness == a.illness && $0.since == a.since } }; if new.isEmpty { seeing = 0; return }
        seeing += 1; if seeing > 2 { for a in new { outbox.append(.saw(a, of: b.id, at: now)) }; saw += new; seeing = 0 }
    }

    /// Once a second: is the phone warm, or late? And have the words been there for long enough?
    private func count(_ time: CFTimeInterval) {
        let m = mailbox.fetch(); if let t = m.trouble { print("the graphics chip: \(t)") }
        for t in m.seen.sorted() where t > 0 {
            if let l = lastSeen, t > l { second.came += 1; second.missed += max(0, Int(((t - l) * Double(pace.rate)).rounded()) - 1) }
            lastSeen = max(lastSeen ?? t, t)
        }
        guard time - second.began >= 1 else { return }
        let all = second.came + second.missed, was = pace; if all > 10 { pace.second(Self.warmth, saving: ProcessInfo.processInfo.isLowPowerModeEnabled, kept: Double(second.came) / Double(all)) }
        second = (time, 0, 0); if pace != was { view?.apply(pace) }
        let stay = visit.isOn || choices.wordsStay || choices.allWords || page != nil || naming || scene?.line.long == true || scene?.line.name.isEmpty == true || scene?.handOpen == true || UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning || !hands.quiet
        if stay { quietSince = time }
        let s = time - quietSince < 9; if s != shown { shown = s }
        let light = sky; scene?.world.wantedHour = light; if Self.near(light) != hour { hour = Self.near(light) }; stand(); witness(); if told != nil { tellWords() }
        if time >= saveAt, !saving { saving = true; Task { await save(); saving = false } }
    }
    private static var warmth: Warmth {
        switch ProcessInfo.processInfo.thermalState { case .nominal: .cool; case .fair: .warm; case .serious: .hot; case .critical: .tooHot; @unknown default: .tooHot }
    }
    /// Only what has changed, so that nothing is laid out again for nothing.
    private func tellWords() {
        guard let s = scene else { return }
        var l = s.line; if let t = told { if CACurrentMediaTime() < t.until { l = t.line } else { told = nil } }
        if lived > now + 120 { l.small = Pages.words.one("waits") }; if let v = visit.line { l = v }
        if l != line { line = l }; if s.kept.parted != parted { parted = s.kept.parted; saveAt = min(saveAt, CACurrentMediaTime() + 1) }
        let all = choices.allWords || UIAccessibility.isSwitchControlRunning, o = told == nil && !visit.isAlone ? s.offers(all: all) : []; if o != offers { offers = o }
        view?.speak(([l.name + " " + l.says, l.small] + l.after).joined(separator: " "), s.offers(all: true).map { ($0, Words.all.aloud($0, in: country)) })
    }

    /// The app goes away, and perhaps for good: everything is asked and written down before the phone lets it sleep.
    func left() {
        guard !away else { return }
        away = true; taken(); view?.pause(true); sound.play(false)
        let job = UIApplication.shared.beginBackgroundTask(expirationHandler: nil), letters = outbox + (keeper == nil ? [] : [.goes(at: now)]), until = now; outbox = []
        Task { if let keeper { for r in letters { await keeper.ask(r) }; seen = await keeper.live(until: until); lived = max(lived, until); scene?.tell(seen); await save() }; UIApplication.shared.endBackgroundTask(job) }
    }
    @ObservationIgnored private var away = false
    func back() {
        daylight = Daylight(zone: TimeZone.current.identifier, offset: TimeZone.current.secondsFromGMT()); if keeper != nil, away { outbox.append(.comes(at: now)) }; away = false; sound.play(choices.sound && ready); _ = mailbox.fetch(); last = nil; lastSeen = nil; second = (CACurrentMediaTime(), 0, 0); touchedNow(); view?.pause(false)
    }

    // Pictures for the pages.

    struct Shot: Equatable {
        enum What: Equatable { case doing(String?, String), alone(String), gift(Gift), body(EntityID) }
        let key: String, what: What, hour: Double, wide: Int, high: Int
        /// A day of it, as it was then.
        static func day(_ e: Being.Experience, hour: Double) -> Shot { Shot(key: "day \(e.at) \(e.event)", what: .doing(e.event.hasPrefix("Action_") ? e.event : nil, e.place), hour: hour, wide: 966, high: 657) }
        /// What it keeps close: a place when there is the light that goes with it, or you, whom it looks at.
        static func close(_ c: Being.Close, hour: Double) -> Shot {
            let h = c.when == "State_Tiredness" ? 0.5 : hour, place = c.what.hasPrefix("PlaceKind_") ? c.what : c.what == "ThingKind_Blanket" ? "PlaceKind_Den" : "PlaceKind_Clearing"
            return Shot(key: "close \(c.what) \(h)", what: c.what == Being.Close.you ? .doing("Action_RunToMeet", place) : .alone(place), hour: h, wide: 564, high: 516)
        }
        static func place(hour: Double) -> Shot { Shot(key: "here \(hour)", what: .alone("PlaceKind_Clearing"), hour: hour, wide: 492, high: 456) }
        static func gift(_ g: Gift) -> Shot { Shot(key: "gift \(g.rawValue)", what: .gift(g), hour: 0, wide: 276, high: 276) }
        static func body(_ id: EntityID) -> Shot { Shot(key: "body \(id)", what: .body(id), hour: 0, wide: 480, high: 420) }
        static func look(_ l: Being.Look, of b: Being) -> Shot { body(b.id) }
    }
    /// What there is a picture of by now. Other ages and other bodies come with app/Beasts.
    func canDraw(_ l: Being.Look, of b: Being) -> Bool { l == b.looks.last }
    func canDraw(_ g: Gift) -> Bool { scene?.has(g) == true }
    func want(_ s: Shot) {
        if case .body(let id) = s.what, id != being?.id { return }
        if pictures[s.key] == nil, !wanted.contains(s) { wanted.append(s) }
    }
    private func take(_ s: Shot, _ renderer: Renderer) throws {
        guard let scene, pictures[s.key] == nil else { return }
        let aspect = Double(s.wide) / Double(s.high), (p, clear) = switch s.what {
        case .doing(let a, let place): (scene.portrait(a, place: place, hour: s.hour, aspect: aspect), false)
        case .alone(let place): (scene.portrait(nil, place: place, hour: s.hour, aspect: aspect, alone: true), false)
        case .gift(let g): (scene.cutout(g), true)
        case .body: (scene.cutout(aspect: aspect), true)
        }
        pictures[s.key] = UIImage(cgImage: try renderer.image(p, width: s.wide, height: s.high, clear: clear)); self.scene?.world.shadeIsGone()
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
