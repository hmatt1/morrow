// The buttons at the lower edge, like thick card: a face, and under it an edge that stands out. Which there are, and whether each can be used, is in the core
// (Buttons.swift). Each can be told without any color: there it is high, touched it is low, what is out in the world has left it empty, and what can't be
// used now is flat. What comes of it is to be seen in the world, and nothing is written about it.
import MorrowCore
import SwiftUI

struct Buttons: View {
    let game: Game, night: Bool, wide: CGFloat
    var body: some View {
        let narrow = wide < 375, across: CGFloat = narrow ? 10 : 14, one: CGFloat = narrow ? 96 : 108
        Wrapping(across: across, down: 16) {
            ForEach(game.pushes) { p in
                Card(says: p.says(in: game.country), picture: CardPicture(p), state: p.state, helps: p.isHelp, stays: p.what == .call ? 0.7 : 0.13, night: night, wide: one, game: game) { game.push(p) }
                    .accessibilityLabel(p.aloud(in: game.country)).accessibilityValue(p.state == .there ? "" : p.state == .out ? "Out there now" : "Not now").transition(.opacity)
            }
            VisitWordsToTouch(visit: game.visit, game: game, night: night, wide: one)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge) // they grow with their words, and stay in one row
    }
}

/// What is on a card.
enum CardPicture {
    case none, whistle, bandage, gift(Gift)
    init(_ p: Push) {
        self = switch p.what { case .call: .whistle; case .feed: .gift(p.food); case .play: .gift(.ball); case .help(.dressing): .bandage; case .help(let g): .gift(g); case .word: .none }
    }
    var isThere: Bool { if case .none = self { false } else { true } }
}

/// One card. Without a picture it is an answer, and less high.
struct Card: View {
    let says: String, picture: CardPicture, state: Push.State, helps, night: Bool, wide: CGFloat, game: Game, act: () -> Void
    /// For how long it stays down, in seconds: a call until its ring is out on the ground.
    let stays: Double
    /// Touched for a moment longer than a quick finger stays, so that one sees it.
    @State private var lit = false
    @State private var shaken: CGFloat = 0
    @ScaledMetric(relativeTo: .title3) private var large: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var still

    init(says: String, picture: CardPicture = .none, state: Push.State = .there, helps: Bool = false, stays: Double = 0.13, night: Bool, wide: CGFloat, game: Game, act: @escaping () -> Void) {
        self.says = says; self.picture = picture; self.state = state; self.helps = helps; self.night = night; self.wide = wide; self.game = game; self.stays = stays; self.act = act
    }

    var body: some View {
        let more = min(1, max(0, (large - 1) / 0.35)), low = lit || state != .there, flat = state == .no && !lit, high: CGFloat = picture.isThere ? 100 + 32 * more : 60 + 12 * more
        Button { act(); if state == .no { shake() } } label: {
            VStack(spacing: 0) {
                if picture.isThere { shown.frame(width: 56 + 10 * more, height: 56 + 10 * more).padding(.top, 10); Spacer(minLength: 0) }
                Text(says).font(.system(size: 20 * large, weight: .heavy, design: .rounded)).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(Color(hex: flat ? (night ? "#b9cfc9" : "#4c5a45") : "#123f48")).padding(.bottom, picture.isThere ? 10 : 0)
            }
            .padding(.horizontal, 6).frame(width: max(wide, picture.isThere ? 0 : 84), height: high)
            .thick(low: low, flat: flat, helps: helps, night: night).offset(x: shaken).contentShape(Rectangle())
        }
        .buttonStyle(Pressing(lit: $lit, stays: stays, game: game)).animation(still ? nil : .easeOut(duration: 0.09), value: low).animation(.easeInOut(duration: 0.2), value: state)
    }
    @ViewBuilder private var shown: some View {
        ZStack {
            switch picture {
            case .none: EmptyView()
            case .whistle: Whistle()
            case .bandage: Bandage()
            case .gift(let g): Drawn(game: game, shot: .gift(g), fits: true)
            }
        }
        // What is out there has left its shadow here.
        .brightness(state == .out && !lit ? -1 : 0).grayscale(state == .no && !lit ? 1 : 0).opacity(state == .out && !lit ? 0.16 : state == .no && !lit ? 0.5 : 1).accessibilityHidden(true)
    }
    /// Not now. Whoever is asked shows the rest.
    private func shake() {
        if still { return }
        Task { for x in [6, -6, 6, -6, 0] as [CGFloat] { withAnimation(.easeInOut(duration: 0.06)) { shaken = x }; try? await Task.sleep(for: .milliseconds(65)) } }
    }
}
/// The card itself: its face, its edge, and how far down it is.
private extension View {
    func thick(low: Bool, flat: Bool = false, helps: Bool = false, night: Bool) -> some View {
        self
            .background { RoundedRectangle(cornerRadius: 26).fill(Color(hex: flat ? (night ? "#48727a" : "#c9cfae") : low ? "#ffd04f" : night ? "#f1e3c0" : "#fff6dc")) }
            .background { RoundedRectangle(cornerRadius: 29).fill(Color(hex: flat ? (night ? "#2c535c" : "#8d9a72") : night ? "#6a3a4c" : "#b8593f")).padding(-3).padding(.bottom, low ? 0 : -7) }
            .background { if helps { RoundedRectangle(cornerRadius: 34).fill(Color(hex: "#ffb52e")).padding(-8).padding(.bottom, low ? 0 : -7) } }
            .offset(y: low ? 7 : helps ? -8 : 0)
    }
}
/// A button in the earth: as above the grass, and with its edge in the layout.
struct GroundButton: View {
    let says: String, aloud: String, wide: CGFloat, game: Game, act: () -> Void
    var body: some View { Card(says: says, night: false, wide: wide, game: game, act: act).accessibilityLabel(aloud).padding(.leading, 3).padding(.bottom, 10).dynamicTypeSize(...DynamicTypeSize.xxxLarge) }
}
/// An answer as wide as the screen, with what it means below it.
struct WideCard: View {
    let says: String, means: String, night: Bool, game: Game, act: () -> Void
    @State private var lit = false
    var body: some View {
        Button(action: act) {
            VStack(alignment: .leading, spacing: 2) { Text(says).font(.system(size: 20, weight: .heavy, design: .rounded)); Text(means).font(.plain(17, .semibold)) }.foregroundStyle(Color(hex: "#123f48")).multilineTextAlignment(.leading)
                .padding(.horizontal, 20).padding(.vertical, 14).frame(maxWidth: .infinity, minHeight: 60, alignment: .leading).thick(low: lit, night: night).contentShape(Rectangle())
        }.buttonStyle(Pressing(lit: $lit, stays: 0.13, game: game)).accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
    }
}
/// It goes down as soon as a finger is on it, and the hand feels that.
private struct Pressing: ButtonStyle {
    @Binding var lit: Bool
    let stays: Double, game: Game
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.onChange(of: configuration.isPressed) { _, on in if on { lit = true; game.pressed() } else { Task { try? await Task.sleep(for: .milliseconds(Int(stays * 1000))); lit = false } } }
    }
}

/// Drawn on 100 by 100, in two flat tones like everything else.
private struct Flat: View {
    let draw: (_ shape: ([CGPoint], String) -> Void, _ round: (CGRect, String) -> Void) -> Void
    var body: some View {
        Canvas { g, size in
            let k = min(size.width, size.height) / 100
            draw({ p, c in var q = Path(); q.move(to: CGPoint(x: p[0].x * k, y: p[0].y * k)); for a in p.dropFirst() { q.addLine(to: CGPoint(x: a.x * k, y: a.y * k)) }; q.closeSubpath(); g.fill(q, with: .color(Color(hex: c))) },
                 { r, c in g.fill(Path(ellipseIn: CGRect(x: r.minX * k, y: r.minY * k, width: r.width * k, height: r.height * k)), with: .color(Color(hex: c))) })
        }
    }
}
private func points(_ l: [(CGFloat, CGFloat)]) -> [CGPoint] { l.map { CGPoint(x: $0.0, y: $0.1) } }
private struct Whistle: View {
    var body: some View {
        Flat { shape, round in
            round(CGRect(x: 33, y: 28, width: 57, height: 57), "#8c2048"); shape(points([(6, 32), (62, 28), (62, 58), (34, 58), (33, 52), (8, 54)]), "#f0406a"); round(CGRect(x: 33, y: 28, width: 54, height: 51), "#f0406a")
            shape(points([(7, 46), (34, 44), (33, 52), (8, 54)]), "#8c2048"); round(CGRect(x: 51, y: 45, width: 22, height: 22), "#3a2448"); shape(points([(32, 30), (45, 29), (43, 41), (35, 41)]), "#3a2448")
        }
    }
}
private struct Bandage: View {
    /// Round at both ends, and lying askew. from, to: which part of it, from its upper edge at -1 to its lower one at 1.
    private static func strip(_ half: CGFloat, _ high: CGFloat, round: Bool, from: CGFloat = -1) -> [CGPoint] {
        var l: [(CGFloat, CGFloat)] = []; let n = 14; func end(_ y: CGFloat) -> CGFloat { round ? half - high + (max(0, high * high - y * y)).squareRoot() : half }
        for i in 0...n { let y = high * (from + (1 - from) * CGFloat(i) / CGFloat(n)); l.append((end(y), y)) }; for i in 0...n { let y = high * (1 - (1 - from) * CGFloat(i) / CGFloat(n)); l.append((-end(y), y)) }
        let c = cos(-0.56), s = sin(-0.56); return l.map { CGPoint(x: 50 + $0.0 * c - $0.1 * s, y: 50 + $0.0 * s + $0.1 * c) }
    }
    var body: some View { Flat { shape, _ in shape(Self.strip(45, 18, round: true), "#f3a07a"); shape(Self.strip(45, 18, round: true, from: 0.25), "#c9624f"); shape(Self.strip(16, 18, round: false), "#fff3da"); shape(Self.strip(16, 18, round: false, from: 0.25), "#dba292") } }
}
