// One screen's life: a world that goes on, a renderer that draws it, and what is measured on the way.
import MorrowCore
import Observation
import QuartzCore
import Synchronization
import UIKit

/// What can be changed on the screen: the means at hand if it gets too warm.
struct Choice: Equatable {
    var country = "wind", hour = 0.0
    /// Percent of the grass, and percent of the screen's breadth and height in pixels.
    var blades = 100, sharpness = 100
    var rate = 60, samples = 4
}

/// What Metal says when a picture is done and when it is seen. It says so on threads of its own, so it is put down here and fetched once a picture.
final class Mailbox: Sendable {
    struct Mail: Sendable { var gpu: [Double] = [], seen: [Double] = [], onTheWay = 0, trouble: String? }
    private let mail = Mutex(Mail())
    var onTheWay: Int { mail.withLock { $0.onTheWay } }
    func sent() { mail.withLock { $0.onTheWay += 1 } }
    func done(_ ms: Double, trouble: String?) { mail.withLock { $0.onTheWay -= 1; if let trouble { $0.trouble = trouble } else { $0.gpu.append(ms) } } }
    func seen(at t: Double) { mail.withLock { $0.seen.append(t) } }
    func fetch() -> Mail { mail.withLock { m in defer { m.gpu = []; m.seen = []; m.trouble = nil }; return m } }
}

@MainActor @Observable final class Game {
    var choice = Choice() { didSet { if choice != oldValue { changed(from: oldValue) } } }
    /// Words and numbers on the screen, or only the picture.
    var bare = false
    private(set) var numbers = ""
    private(set) var trouble: String?
    private(set) var loading = true
    private(set) var run: Run?
    private(set) var slower: Slower?
    private(set) var slowerWords: String?
    private(set) var results: [Result] = Saved.read()

    /// What the count of pictures needs from one to the next.
    private struct Count { var last: CFTimeInterval?, seen: CFTimeInterval?, second = Span(), began: CFTimeInterval = 0, recent: [Span] = [] }
    @ObservationIgnored private var world: World?
    @ObservationIgnored private var renderer: Renderer?
    @ObservationIgnored private let mailbox = Mailbox()
    @ObservationIgnored private var so = Count()
    @ObservationIgnored weak var view: StageView?

    init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        do { renderer = try Renderer() } catch { trouble = "\(error)" }
    }

    func begin(_ c: Choice) { choice = c; if world == nil { load() } }
    private func load() {
        loading = true; let id = choice.country
        Task {
            let l = await Task.detached(priority: .userInitiated) { Load(id) }.value
            guard id == choice.country else { return }
            do { try renderer?.go(to: l); world = World(l.place, hour: choice.hour) } catch { trouble = "\(error)" }
            loading = false; fresh()
        }
    }
    private func changed(from old: Choice) {
        if choice.country != old.country { stop(); load() }
        world?.wantedHour = choice.hour; view?.apply(choice); so.recent = []; fresh()
    }
    /// Begins to count anew, so that a pause isn't taken for a picture that came late.
    private func fresh() { _ = mailbox.fetch(); so.last = nil; so.seen = nil; so.second = Span(); so.began = 0 }

    func drag(_ dx: Double, _ dy: Double) { world?.drag(dx, dy) }
    func happen() { world?.happen() }

    // A picture.

    func tick(_ now: CFTimeInterval, _ layer: CAMetalLayer) {
        guard world != nil, let renderer, layer.drawableSize.width > 0 else { return }
        count(now)
        guard mailbox.onTheWay < Renderer.atOnce else { return } // the GPU isn't done: this picture is left out, and counted as missed
        let dt = min(now - (so.last ?? now - 1 / 60), 1 / 20); so.last = now
        guard var w = world else { return }
        world = nil // taken out, not copied: two of them would mean copying all footprints in every picture
        w.step(max(dt, 1 / 240)); let p = w.picture(layer.drawableSize.width / layer.drawableSize.height); world = w
        do {
            guard let drawable = layer.nextDrawable() else { return }
            let commands = try renderer.draw(p, to: drawable.texture, samples: choice.samples, blades: Double(choice.blades) / 100, work: slower?.work ?? 1), box = mailbox
            commands.addCompletedHandler { @Sendable c in box.done((c.gpuEndTime - c.gpuStartTime) * 1000, trouble: c.status == .completed ? nil : "The graphics chip gave up: \(c.error.map { "\($0)" } ?? "no reason")") }
            #if !targetEnvironment(simulator)
            drawable.addPresentedHandler { @Sendable d in box.seen(at: d.presentedTime) }
            #else
            box.seen(at: now) // the simulator doesn't say when a picture is seen
            #endif
            box.sent(); commands.present(drawable); commands.commit()
        } catch { trouble = "\(error)" }
    }

    private func count(_ now: CFTimeInterval) {
        let m = mailbox.fetch(); if let t = m.trouble { trouble = t }
        for g in m.gpu { so.second.gpu.add(g) }
        for t in m.seen.sorted() where t > 0 { if let l = so.seen, t > l { so.second.stood(t - l, rate: choice.rate) }; so.seen = max(so.seen ?? t, t) }
        if so.began == 0 { so.began = now }
        guard now - so.began >= 1 else { return }
        so.second.warmth = Self.warmth; let s = so.second; so.second = Span(); so.began = now
        so.recent.append(s); if so.recent.count > 5 { so.recent.removeFirst() }
        var all = Span(); for r in so.recent { all.add(r) }
        numbers = String(format: "GPU %.1f ms, slowest 5%% %.1f\n%d of %d frames, %@\n%@", all.gpu.at(0.5), all.gpu.at(0.95), Int((Double(all.shown) / Double(so.recent.count)).rounded()), choice.rate, s.warmth.words, layerSize)
        if var r = run { r.second(s, charging: Self.charging, saving: ProcessInfo.processInfo.isLowPowerModeEnabled); run = r; if r.done { finish() } }
        if var q = slower { q.second(s); slower = q; if q.done { slowerWords = q.words(rate: choice.rate); slower = nil; so.recent = []; quiet() } }
    }

    // The two measurements.

    func start() { stop(); so.recent = []; bare = true; fresh(); run = Run(setup); quiet() }
    func startSlower() { stop(); so.recent = []; slowerWords = nil; fresh(); slower = Slower(); quiet() }
    /// Ends what runs, by hand or because the app was left. What was measured until then is kept, and says that it was broken off.
    func stop() { if run != nil { finish() }; slower = nil; quiet() }
    private func finish() {
        guard let r = run else { return }
        run = nil; bare = false; quiet(); guard r.spent > 0 else { return }
        results.insert(r.result(at: Date()), at: 0); results = Array(results.prefix(20)); Saved.write(results)
    }
    /// A run mustn't end because the screen goes dark.
    private func quiet() { UIApplication.shared.isIdleTimerDisabled = run != nil || slower != nil }
    func left() { stop(); view?.pause(true) }
    func back() { fresh(); view?.pause(false) }

    private var layerSize: String { view.map { "\(Int($0.metal.drawableSize.width)) × \(Int($0.metal.drawableSize.height))" } ?? "" }
    private var setup: Setup {
        var s = Setup(), u = utsname(); uname(&u)
        s.phone = withUnsafeBytes(of: u.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        s.system = UIDevice.current.systemVersion; s.build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        s.country = choice.country; s.size = layerSize; s.rate = choice.rate; s.samples = renderer?.samples(choice.samples) ?? choice.samples; s.blades = choice.blades; s.sharpness = choice.sharpness
        s.brightness = Int(((view?.window?.windowScene?.screen.brightness ?? 0) * 100).rounded()); s.charging = Self.charging; s.saving = ProcessInfo.processInfo.isLowPowerModeEnabled
        return s
    }
    private static var charging: Bool { [.charging, .full].contains(UIDevice.current.batteryState) }
    private static var warmth: Warmth {
        switch ProcessInfo.processInfo.thermalState { case .nominal: .cool; case .fair: .warm; case .serious: .hot; case .critical: .tooHot; @unknown default: .tooHot }
    }

    // Pictures for comparing with the web version: `-moments`, and the app ends when they are there.

    /// At once, and not when a buffer is full, so that it is there even if the app falls over.
    private static func say(_ s: String) { FileHandle.standardOutput.write(Data((s + "\n").utf8)) }
    static func takeMoments() async {
        let to = URL.documentsDirectory.appending(path: "moments")
        do {
            try FileManager.default.createDirectory(at: to, withIntermediateDirectories: true)
            let renderer = try Renderer(), width = 1179; var load: Load?
            for m in Moment.all {
                if load?.place.country.id != m.country { let id = m.country, l = await Task.detached { Load(id) }.value; try renderer.go(to: l); load = l }
                guard let load else { continue }
                var w = World(load.place, m); let p = w.picture(m.aspect), image = try renderer.image(p, width: width, height: Int((Double(width) / m.aspect).rounded()))
                guard let png = UIImage(cgImage: image).pngData() else { throw Renderer.Trouble("no png") }
                try png.write(to: to.appending(path: m.name + ".png")); say("moment \(m.name)")
            }
            say("moments done"); exit(0)
        } catch { say("moments failed: \(error)"); exit(1) }
    }
}

/// The last runs, in a file of the app's own.
private enum Saved {
    static var file: URL { URL.applicationSupportDirectory.appending(path: "runs.json") }
    static func read() -> [Result] { (try? JSONDecoder().decode([Result].self, from: Data(contentsOf: file))) ?? [] }
    static func write(_ r: [Result]) {
        try? FileManager.default.createDirectory(at: URL.applicationSupportDirectory, withIntermediateDirectories: true)
        try? JSONEncoder().encode(r).write(to: file, options: .atomic)
    }
}

/// The picture itself. A finger turns the camera, a tap hides the words or brings them back.
final class StageView: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    var metal: CAMetalLayer { layer as! CAMetalLayer }
    private let game: Game
    private var link: CADisplayLink?, choice = Choice()

    init(_ game: Game) {
        self.game = game; super.init(frame: .zero); game.view = self
        metal.device = MTLCreateSystemDefaultDevice(); metal.pixelFormat = .bgra8Unorm; metal.framebufferOnly = true; metal.maximumDrawableCount = Renderer.atOnce; metal.isOpaque = true
        metal.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tap))); addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(pan)))
        isAccessibilityElement = true; accessibilityLabel = "A ball walking through the grass"; apply(game.choice)
    }
    required init?(coder: NSCoder) { nil }

    override func didMoveToWindow() {
        super.didMoveToWindow(); link?.invalidate(); link = nil
        guard window != nil else { return }
        let l = CADisplayLink(target: self, selector: #selector(tick)); l.add(to: .main, forMode: .common); link = l; apply(choice)
    }
    override func layoutSubviews() { super.layoutSubviews(); fit() }
    private func fit() {
        let scale = (window?.windowScene?.screen.nativeScale ?? 3) * Double(choice.sharpness) / 100
        contentScaleFactor = scale; metal.drawableSize = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
    }
    func apply(_ c: Choice) { choice = c; let r = Float(c.rate); link?.preferredFrameRateRange = CAFrameRateRange(minimum: r, maximum: r, preferred: r); fit() }
    func pause(_ p: Bool) { link?.isPaused = p }
    @objc private func tick(_ l: CADisplayLink) { game.tick(l.timestamp, metal) }
    @objc private func tap() { if game.run == nil { game.bare.toggle() } }
    @objc private func pan(_ g: UIPanGestureRecognizer) { let t = g.translation(in: self); g.setTranslation(.zero, in: self); game.drag(t.x, t.y) }
}
