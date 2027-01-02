// Where the world is drawn and touched. Fingers go to the game as they are; what they mean is worked out in the core (Hands).
import MorrowCore
import QuartzCore
import SwiftUI
import UIKit

final class StageView: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    var metal: CAMetalLayer { layer as! CAMetalLayer }
    private let game: Game
    private var link: CADisplayLink?, pace = Pace(), ids: [ObjectIdentifier: Int] = [:], nextFinger = 0

    init(_ game: Game) {
        self.game = game; super.init(frame: .zero); game.view = self
        metal.device = MTLCreateSystemDefaultDevice(); metal.pixelFormat = .bgra8Unorm; metal.framebufferOnly = true; metal.maximumDrawableCount = Renderer.atOnce; metal.isOpaque = true
        metal.colorspace = CGColorSpace(name: CGColorSpace.sRGB); isMultipleTouchEnabled = true
        isAccessibilityElement = true; accessibilityTraits = [.updatesFrequently]
    }
    required init?(coder: NSCoder) { nil }

    override func didMoveToWindow() {
        super.didMoveToWindow(); link?.invalidate(); link = nil
        guard window != nil else { return }
        let l = CADisplayLink(target: self, selector: #selector(tick)); l.add(to: .main, forMode: .common); link = l; apply(pace)
    }
    override func layoutSubviews() { super.layoutSubviews(); fit() }
    private func fit() {
        let scale = (window?.windowScene?.screen.nativeScale ?? 3) * pace.sharpness
        contentScaleFactor = scale; metal.drawableSize = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
    }
    func apply(_ p: Pace) { pace = p; let r = Float(p.rate); link?.preferredFrameRateRange = CAFrameRateRange(minimum: r, maximum: r, preferred: r); fit() }
    func pause(_ p: Bool) { link?.isPaused = p }
    @objc private func tick(_ l: CADisplayLink) { game.tick(l.timestamp, metal) }

    // Fingers. Their times are those of the display link, seconds since the phone was started.

    private func touch(_ t: UITouch) -> Hands.Touch { let p = t.location(in: self); return Hands.Touch(ids[ObjectIdentifier(t)] ?? 0, p.x, p.y) }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { for t in touches { nextFinger += 1; ids[ObjectIdentifier(t)] = nextFinger; game.down(touch(t), at: t.timestamp, in: bounds.size) } }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { for t in touches { game.moved(touch(t), at: t.timestamp) } }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { for t in touches { if let id = ids.removeValue(forKey: ObjectIdentifier(t)) { game.up(id, at: t.timestamp, height: bounds.height) } } }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { ids = [:]; game.taken() }

    /// A double tap with VoiceOver: a tap on an egg; a hand on anybody else, and off again.
    override func accessibilityActivate() -> Bool { game.say(game.offers.contains(.knock) ? .knock : game.offers.contains(.letGo) ? .letGo : .touch); return true }
    /// What VoiceOver says of the world, and everything that can be done in it.
    func speak(_ line: String, _ words: [(Word, String)]) {
        if accessibilityLabel != line { accessibilityLabel = line }
        if accessibilityCustomActions?.map(\.name) != words.map(\.1) + ["Who it is"] {
            accessibilityCustomActions = words.map { w, aloud in UIAccessibilityCustomAction(name: aloud) { [weak self] _ in self?.game.say(w); return true } }
                + [UIAccessibilityCustomAction(name: "Who it is") { [weak self] _ in self?.game.page = .who; return true }]
        }
    }
}

struct Stage: UIViewRepresentable {
    let game: Game
    func makeUIView(context: Context) -> StageView { StageView(game) }
    func updateUIView(_ view: StageView, context: Context) {}
}
