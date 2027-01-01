// The game on the screen: hands go in, requests go out to life, what life shows comes back, and a picture of it is drawn sixty times a second.
import MorrowCore
import Observation
import QuartzCore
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
    private(set) var name = ""
    private(set) var says = ""
    private(set) var small = ""
    private(set) var offers: [Word] = []
    private(set) var shown = true
    private(set) var ready = false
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
    /// Which page is open, if one is.
    var page: Page? { didSet { if page != oldValue { touchedNow() } } }
    var choices = Choices() { didSet { if choices != oldValue { apply() } } }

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
    /// Life never goes back. If somebody sets the clock back, it goes on from where it was, and this is how far ahead of the clock it is.
    @ObservationIgnored private var ahead: Second = 0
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
    private var clock: Second { Second(Date().timeIntervalSince1970) }
    private var now: Second { clock + ahead }
    private static var folder: URL { URL.applicationSupportDirectory.appending(path: "Saves") }

    /// Goes on from what was saved, or begins. Whoever lives there has lived all the time in between, so that comes first, beside the main thread.
    func begin() {
        guard keeper == nil, renderer != nil, !beginning else { return }
        beginning = true; let clock = clock, rehearsal = rehearsal, folder = Self.folder
        Task {
            do {
                let (k, s, save, l) = try await Task.detached(priority: .userInitiated) { () async throws -> (Keeper, Seen, Save?, Load) in
                    let found = rehearsal ? nil : try Saves.read(in: folder) { ($0, try StandIn(saved: Data($0.life))) }, life = found?.1 ?? StandIn(now: clock)
                    let k = Keeper(life, waiting: found?.0.waiting ?? []), s = await k.live(until: max(clock, life.seen.now)); return (k, s, found?.0, Load(found?.0.country ?? "wind"))
                }.value
                if let save { country = save.country; choices = save.choices; Self.tell("went on after \(clock - save.written) seconds") } else { Self.tell("began") }
                try renderer?.go(to: l); keeper = k; seen = s; ahead = max(0, s.now - self.clock); lived = s.now
                scene = Encounter(World(l.place, hour: sky), s); hour = Self.near(sky); saveAt = CACurrentMediaTime() + 1
                ready = true; apply(); quietSince = CACurrentMediaTime() + 3
            } catch { beginning = false; trouble = error is Save.Trouble || error is DecodingError ? "What was saved here can\u{2019}t be read. Nothing has been deleted." : "\(error)" }
        }
    }
    @ObservationIgnored private var beginning = false
    /// How light it is outside now.
    private var sky: Double { fixed ?? daylight.hour(clock) }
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
        default: if let d = w.deed() { act([d]) }
        }
        tellWords()
    }
    private func act(_ deeds: [Deed]) {
        guard !deeds.isEmpty, scene != nil else { return }
        for d in deeds { outbox += scene!.act(d, now: now) }
        feel(); tellWords()
    }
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
        saveAt = CACurrentMediaTime() + 60; do { try await keeper.save(in: Self.folder, country: country, choices: choices); if unsaved { unsaved = false } } catch { print("not saved: \(error)"); unsaved = true; saveAt = CACurrentMediaTime() + 10 }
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
            for _ in 0..<steps { s.step(gone / Double(steps)) }
            let p = s.picture(layer.drawableSize.width / layer.drawableSize.height); scene = s; sound.tell(s.heard)
            guard let drawable = layer.nextDrawable() else { return }
            let commands = try renderer.draw(p, to: drawable.texture), box = mailbox
            commands.addCompletedHandler { @Sendable c in box.done(c.status == .completed ? nil : c.error.map { "\($0)" }) }
            #if !targetEnvironment(simulator)
            drawable.addPresentedHandler { @Sendable d in box.seen(at: d.presentedTime) }
            #endif
            box.sent(); commands.present(drawable); commands.commit()
        } catch { trouble = "\(error)" }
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
        let stay = choices.wordsStay || choices.allWords || page != nil || scene?.handOpen == true || UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning || !hands.quiet
        if stay { quietSince = time }
        let s = time - quietSince < 9; if s != shown { shown = s }
        let light = sky; scene?.world.wantedHour = light; if Self.near(light) != hour { hour = Self.near(light) }; stand()
        if time >= saveAt, !saving { saving = true; Task { await save(); saving = false } }
    }
    private static var warmth: Warmth {
        switch ProcessInfo.processInfo.thermalState { case .nominal: .cool; case .fair: .warm; case .serious: .hot; case .critical: .tooHot; @unknown default: .tooHot }
    }
    /// Only what has changed, so that nothing is laid out again for nothing.
    private func tellWords() {
        guard let s = scene, let l = s.line else { return }
        if l.name != name { name = l.name }; if l.says != says { says = l.says }; if l.small != small { small = l.small }
        let all = choices.allWords || UIAccessibility.isSwitchControlRunning, o = s.offers(all: all); if o != offers { offers = o }
        view?.speak(name + " " + says, s.offers(all: true).map { ($0, Words.all.aloud($0, in: country)) })
    }

    /// The app goes away, and perhaps for good: everything is asked and written down before the phone lets it sleep.
    func left() {
        guard !away else { return }
        away = true; taken(); view?.pause(true); sound.play(false)
        let job = UIApplication.shared.beginBackgroundTask(expirationHandler: nil), letters = outbox, until = now; outbox = []
        Task { if let keeper { for r in letters { await keeper.ask(r) }; seen = await keeper.live(until: until); lived = max(lived, until); scene?.tell(seen); await save() }; UIApplication.shared.endBackgroundTask(job) }
    }
    @ObservationIgnored private var away = false
    func back() {
        away = false; daylight = Daylight(zone: TimeZone.current.identifier, offset: TimeZone.current.secondsFromGMT()); if keeper != nil { ahead = max(0, lived - clock) }; sound.play(choices.sound && ready); _ = mailbox.fetch(); last = nil; lastSeen = nil; second = (CACurrentMediaTime(), 0, 0); touchedNow(); view?.pause(false)
    }

    // Pictures for the pages.

    struct Shot: Equatable { let key: String, action: String?, place: String, hour: Double, wide: Int, high: Int }
    func want(_ s: Shot) { if pictures[s.key] == nil, !wanted.contains(s) { wanted.append(s) } }
    private func take(_ s: Shot, _ renderer: Renderer) throws {
        guard let scene, pictures[s.key] == nil else { return }
        pictures[s.key] = UIImage(cgImage: try renderer.image(scene.portrait(s.action, place: s.place, hour: s.hour, aspect: Double(s.wide) / Double(s.high)), width: s.wide, height: s.high)); self.scene?.world.shadeIsGone()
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
