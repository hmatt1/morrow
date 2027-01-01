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

/// What somebody has chosen on the page of settings. What the phone says already (text size, contrast, less motion, VoiceOver) isn't asked again.
struct Choices: Codable, Equatable {
    /// Every word there is, all the time, for whoever would rather not use gestures.
    var allWords = false
    /// Words stay when nobody touches anything.
    var wordsStay = false
    /// The camera doesn't drift.
    var calm = false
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
    /// 0 day, .5 dusk, 1 night.
    private(set) var hour: Double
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
    @ObservationIgnored private var second = (began: 0.0, came: 0, missed: 0)
    @ObservationIgnored private var wanted: [Shot] = []
    @ObservationIgnored weak var view: StageView?

    init(hour: Double) {
        self.hour = hour
        do { renderer = try Renderer() } catch { trouble = "\(error)" }
    }
    private var now: Second { Second(Date().timeIntervalSince1970) }

    /// Goes to a country, with whoever lives there.
    func begin() {
        guard keeper == nil else { return }
        let life = StandIn(now: now), id = country; keeper = Keeper(life); seen = life.seen
        Task {
            let l = await Task.detached(priority: .userInitiated) { Load(id) }.value
            do { try renderer?.go(to: l) } catch { trouble = "\(error)"; return }
            scene = Encounter(World(l.place, hour: hour), seen); apply(); tellWords(); ready = true; quietSince = CACurrentMediaTime() + 3
        }
    }
    private func apply() { scene?.world.calm = choices.calm || UIAccessibility.isReduceMotionEnabled; tellWords() }

    // Hands.

    /// Somebody is there: the words come back, and stay for a while.
    func touchedNow() { quietSince = max(quietSince, CACurrentMediaTime()); if !shown { shown = true } }

    func down(_ t: Hands.Touch, at time: Double, in size: CGSize) { touchedNow(); guard let s = scene else { return }; act(hands.down(t, at: time, under: s.under(t.x / size.width, t.y / size.height, finger: 26 / size.height))) }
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
        tellWords()
    }
    func call(it name: String) {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines); guard !n.isEmpty, let b = seen.beings.first else { return }
        outbox.append(Request(.name(b.id, String(n.prefix(24))), at: now))
    }

    // Life, beside the main thread. One talk at a time, so that what was asked first arrives first.

    private func talk() {
        guard !talking, let keeper, !outbox.isEmpty || now > lived else { return }
        talking = true; let letters = outbox, until = now; outbox = []
        Task {
            for r in letters { await keeper.ask(r) }
            let s = await keeper.live(until: until); for r in await keeper.lost { print("LOST, and that must never be: \(r)") }; lived = until; talking = false; seen = s; scene?.tell(s); tellWords()
        }
    }

    // A picture.

    func tick(_ time: CFTimeInterval, _ layer: CAMetalLayer) {
        guard scene != nil, let renderer, layer.drawableSize.width > 0 else { return }
        count(time); act(hands.wait(until: time)); talk()
        guard mailbox.onTheWay < Renderer.atOnce else { return } // the GPU isn't done: this picture is left out
        let dt = min(max(time - (last ?? time - 1 / 60), 1 / 240), 1 / 20); last = time
        do {
            if !wanted.isEmpty { try take(wanted.removeFirst(), renderer) }
            guard var s = scene else { return }
            scene = nil // taken out, not copied: two of them would mean copying all footprints in every picture
            s.step(dt); let p = s.picture(layer.drawableSize.width / layer.drawableSize.height); scene = s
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

    func left() { taken(); view?.pause(true) }
    func back() { _ = mailbox.fetch(); last = nil; lastSeen = nil; second = (CACurrentMediaTime(), 0, 0); touchedNow(); view?.pause(false) }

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
