// What is heard and felt. Which sound that is the core decides (Sounds/Ears.swift), and it mixes them, too; here they are only brought to the loudspeaker. The ring switch
// turns it off, and music that somebody listens to goes on.
import AVFoundation
import MorrowCore
import Synchronization
import UIKit

/// What the game says and the loudspeaker's own thread reads. That thread never waits: if the game is writing just then, it goes on with what it knew.
private final class Told: Sendable { let now = Mutex(Hearing()), bank = Mutex<Bank?>(nil) }
/// Only the loudspeaker's thread ever touches it.
private final class Player: @unchecked Sendable { var sounds: Mixer; init(_ rate: Double) { sounds = Mixer(rate: rate) } }

@MainActor final class Sound {
    private let told = Told()
    private var engine: AVAudioEngine?, wanted = false, changed: (any NSObjectProtocol)?
    /// All sounds, for the rate of this loudspeaker. They stay here as long as the app does, so that the loudspeaker's thread never has to let go of the last of them.
    private var bank: Bank?, reads: Task<Void, Never>?

    /// What there is to hear now.
    func tell(_ h: Hearing) { told.now.withLock { $0 = h } }

    func play(_ on: Bool) {
        wanted = on
        if on { start() } else { engine?.stop(); engine = nil }
    }
    private func start() {
        guard engine == nil || engine?.isRunning == false else { return }
        let session = AVAudioSession.sharedInstance()
        do {
            // Ambient: it obeys the ring switch, mixes with other sound, and stops when the app goes away.
            try session.setCategory(.ambient); try session.setActive(true)
            let rate = session.sampleRate > 0 ? session.sampleRate : 48000, e = AVAudioEngine()
            guard let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2) else { return }
            read(rate); let source = Self.source(told, format, rate); e.attach(source); e.connect(source, to: e.mainMixerNode, format: format); e.prepare(); try e.start(); engine = e
            if let changed { NotificationCenter.default.removeObserver(changed) }
            // Headphones come and go, and then it has to begin anew.
            changed = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: e, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { guard let self, self.wanted else { return }; self.engine = nil; self.start() }
            }
        } catch { print("no sound: \(error)"); engine = nil }
    }
    /// From the files to samples, beside everything else. Until they are there it is quiet, and what has happened meanwhile isn't heard afterwards.
    private func read(_ rate: Double) {
        if bank?.rate == rate { return }; reads?.cancel()
        reads = Task { [told] in
            let new = await Task.detached(priority: .userInitiated) { Bank(rate: rate) }.value; guard !Task.isCancelled else { return }; if new == nil { print("no sounds to read") }
            bank = new; told.bank.withLock { $0 = new }
        }
    }
    /// Made outside the main actor: the block runs on a thread of its own, and Swift would stop the app if it took it for one of the main thread's.
    private nonisolated static func source(_ told: Told, _ format: AVAudioFormat, _ rate: Double) -> AVAudioSourceNode {
        let player = Player(rate)
        return AVAudioSourceNode(format: format) { @Sendable _, _, n, list in
            if let h = told.now.withLockIfAvailable({ $0 }) { player.sounds.cued = h }
            if player.sounds.bank == nil, let b = told.bank.withLockIfAvailable({ $0 }) ?? nil, b.rate == rate { player.sounds.bank = b }
            let b = UnsafeMutableAudioBufferListPointer(list)
            guard b.count >= 2, let l = b[0].mData?.assumingMemoryBound(to: Float.self), let r = b[1].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            player.sounds.render(l, r, Int(n)); return noErr
        }
    }
}

/// What a hand feels. The phone itself knows whether somebody wants that at all.
@MainActor final class Feeling {
    private let soft = UIImpactFeedbackGenerator(style: .soft), light = UIImpactFeedbackGenerator(style: .light), hard = UIImpactFeedbackGenerator(style: .rigid), heavy = UIImpactFeedbackGenerator(style: .heavy)
    /// A finger has come down: the motor wakes up, so that it isn't late.
    func ready() { soft.prepare(); light.prepare(); hard.prepare(); heavy.prepare() }
    func feel(_ f: Felt) {
        switch f {
        case .touched: soft.impactOccurred(intensity: 0.75)
        case .stroked: soft.impactOccurred(intensity: 0.35)
        case .met(let i): (i.kind == .soft ? soft : i.kind == .light ? light : hard).impactOccurred(intensity: i.much)
        case .knocked: light.impactOccurred(intensity: 0.8)
        case .taken: light.impactOccurred(intensity: 0.5)
        case .bounced(let hard): soft.impactOccurred(intensity: 0.25 + 0.6 * hard)
        case .tugged(let hard): soft.impactOccurred(intensity: 0.3 + 0.5 * hard)
        case .refused: soft.impactOccurred(intensity: 0.5) // once, and dull
        case .egg(let n): // the shell is dry, and breaks hard; a knock from inside comes out to the hand; and whoever turns over in there is soft
            switch n.kind {
            case .tap: light.impactOccurred(intensity: 0.3 + 0.7 * n.loud)
            case .crack: // just after the tap, as if it gave way under the finger
                Task { try? await Task.sleep(for: .milliseconds(28)); hard.impactOccurred(intensity: 0.25 + 0.75 * n.loud) }
            case .breaks: heavy.impactOccurred(intensity: 1); Task { for (wait, much) in [(45, 0.9), (60, 0.6), (85, 0.75), (120, 0.4)] { try? await Task.sleep(for: .milliseconds(wait)); hard.impactOccurred(intensity: much) } }
            case .knock: light.impactOccurred(intensity: 0.45 + 0.55 * n.loud)
            case .stir: soft.impactOccurred(intensity: 0.2 + 0.4 * n.loud)
            case .straw: soft.impactOccurred(intensity: 0.35 + 0.5 * n.loud)
            case .thud, .flake, .eye: break // nobody has a hand in that
            }
        case .answered: // two beats, like a heart
            soft.impactOccurred(intensity: 0.55); Task { try? await Task.sleep(for: .milliseconds(130)); soft.impactOccurred(intensity: 0.9) }
        }
    }
}
