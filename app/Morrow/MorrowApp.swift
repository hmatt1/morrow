// The screen: the world from edge to edge, words in its sky, a few to touch at its lower edge, and the earth that can be pulled up from below.
import MorrowCore
import SwiftUI
import UIKit

/// Launch arguments, for the pictures the workflow takes: -moments, -outside (the widgets), or -hour .5 -do touch,give -page days -deep 600 -words -as egg -country marsh. With one of them nothing is read from
/// what was saved and nothing written, so that each picture begins alike.
enum Asked {
    private static let all = ProcessInfo.processInfo.arguments
    static func has(_ n: String) -> Bool { all.contains("-" + n) }
    static var anything: Bool { ["hour", "do", "page", "words", "as", "country", "visit"].contains(where: has) }
    static func value(_ n: String) -> String? { all.firstIndex(of: "-" + n).flatMap { $0 + 1 < all.count ? all[$0 + 1] : nil } }
}

@main struct MorrowApp: App {
    var body: some Scene {
        WindowGroup {
            if Asked.has("creatures") { Color.black.ignoresSafeArea().task { await CreatureMoments.take() } } else if Asked.has("moments") { Color.black.ignoresSafeArea().task { await Game.takeMoments() } } else { play }
        }
    }
    @ViewBuilder private var play: some View {
        #if targetEnvironment(simulator)
        if Asked.has("outside") { Faces() } else { Play() }
        #else
        Play()
        #endif
    }
}

struct Play: View {
    @State private var game = Game(hour: Asked.value("hour").flatMap(Double.init) ?? (Asked.anything ? 0 : nil), rehearsal: Asked.anything)
    /// How far a finger has pulled the earth up or down, in points.
    @State private var pulled: CGFloat = 0
    /// The page that is seen while it goes away, too.
    @State private var last = Page.who
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.colorSchemeContrast) private var contrast

    private var ink: Ink { Ink(game.hour) }
    private var shown: Bool { game.ready && game.shown && game.page == nil && !game.naming && !game.asking }
    private var giving: Bool { game.page == nil && game.offers.contains(.back) }
    private var strong: Bool { contrast == .increased || game.choices.clear }
    /// How far somebody has dug down on a page.
    @State private var dug: CGFloat = 0
    /// How far down the words in the sky reach, in points.
    @State private var reach: CGFloat = 170
    /// How often the ground has been pulled up: each time one begins at the top.
    @State private var times = 0

    var body: some View {
        ZStack {
            GeometryReader { space in
                let high: CGFloat = space.size.height + space.safeAreaInsets.top + space.safeAreaInsets.bottom, top: CGFloat = 198
                // Whoever pulls at the lower edge pulls the ground up, and the country comes with it: the beast stands on the edge, and goes on living.
                let lift = min(460, max(120, game.feet * high - top - 50)), up = game.page != nil
                ZStack(alignment: .top) {
                    ink.halo.ignoresSafeArea()
                    Stage(game: game).ignoresSafeArea().offset(y: game.naming ? -150 : up ? min(0, pulled - lift) - dug : max(-lift, min(0, pulled))).animation(still ? nil : .easeInOut(duration: 0.9), value: game.feet).animation(still ? nil : .easeInOut(duration: 0.4), value: game.naming)
                    light(space.size, high, space.safeAreaInsets.top)
                    if shown { VisitTargets(visit: game.visit, size: space.size, high: high, above: space.safeAreaInsets.top, feels: game.choices.touch) }
                    foot.opacity(shown && !giving ? 1 : 0).animation(.easeInOut(duration: 0.9), value: shown)
                    VStack(spacing: 0) { sky; Spacer(minLength: 0) }.opacity(shown ? 1 : 0).animation(.easeInOut(duration: up ? 0.25 : 0.9), value: shown)
                    VStack(spacing: 0) { Spacer(minLength: 0); hand.opacity(shown && !giving ? 1 : 0).animation(.easeInOut(duration: 0.4), value: shown).animation(.easeInOut(duration: 0.25), value: giving) }
                    VStack(spacing: 0) { Spacer(minLength: 0); if giving { Leaf(game: game, wide: space.size.width).transition(still ? .opacity : .move(edge: .bottom)) } }.ignoresSafeArea().animation(still ? nil : .spring(response: 0.45, dampingFraction: 0.72), value: giving).allowsHitTesting(giving)
                    Underground(game: game, page: game.page ?? last, wide: space.size.width, top: top, close: close, dug: $dug)
                        .id(times).ignoresSafeArea().offset(y: up ? max(0, pulled) : high + 2 - top + min(0, pulled)).opacity(!up && pulled == 0 && still ? 0 : 1).allowsHitTesting(up).accessibilityHidden(!up)
                    VStack(spacing: 0) { Spacer(minLength: 0); Ways(game: game, page: game.page ?? last, below: space.safeAreaInsets.bottom, close: close, pulled: { pulled = max(0, $0) }, let_go: { if $0 > 110 { close() } else { settle() } }) }
                        .ignoresSafeArea().offset(y: up ? 0 : 460).allowsHitTesting(up).accessibilityHidden(!up)
                    if let t = game.trouble { Text(t).font(.line(17)).foregroundStyle(ink.sky).padding(30).frame(maxHeight: .infinity) }
                }
                .onChange(of: [reach, high, game.naming ? 1 : 0], initial: true) { _, _ in game.wordsReach = min(0.6, game.naming ? (space.safeAreaInsets.top + 190 + 150) / high : reach / high) } // while it gets a name, the picture stands 150 higher
            }.ignoresSafeArea(.keyboard)
            if game.naming { Naming(game: game, ink: ink).transition(.opacity) }
            if game.asking { FirstQuestion(game: game, ink: ink).transition(.opacity) }
            if game.leaving { Color(game.soil.earth).ignoresSafeArea().transition(.opacity).accessibilityHidden(true) }
        }
        .animation(.easeInOut(duration: 0.4), value: game.leaving).animation(.easeInOut(duration: 0.6), value: game.asking)
        .animation(.easeInOut(duration: 0.35), value: game.naming)
        .statusBarHidden().persistentSystemOverlays(.hidden).defersSystemGestures(on: .bottom)
        .task {
            if Asked.has("words") { game.choices.allWords = true }
            game.begin(); await rehearse()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in game.scarce() }
        .onChange(of: phase) { _, now in if now == .active { game.back(); game.visit.wake() } else if now == .background || now == .inactive { game.left() }; if now == .background { game.visit.rest() } }
        .onChange(of: game.page) { was, now in if let now { last = now } else if was != nil { dug = 0; Task { try? await Task.sleep(for: .milliseconds(600)); if game.page == nil { times += 1 } } } }
    }

    private func open(_ p: Page) { withAnimation(still ? nil : .spring(response: 0.5, dampingFraction: 0.88)) { game.page = p; pulled = 0 } }
    private func close() { withAnimation(still ? nil : .spring(response: 0.42, dampingFraction: 0.95)) { game.page = nil; pulled = 0 } }
    private func settle() { withAnimation(still ? nil : .spring(response: 0.35, dampingFraction: 0.9)) { pulled = 0 } }

    /// Its name and what it does. Touching that opens who it is, as pulling up does.
    private var sky: some View {
        let l = game.line, size: CGFloat = l.long ? 27 : 23
        var line = AttributedString(l.name), rest = AttributedString((l.name.isEmpty ? "" : " ") + l.says); line.swiftUI.font = Font.name(size); rest.swiftUI.font = strong ? Font.word(size) : Font.line(size); line.append(rest)
        let strong = strong || ink.night, round = strong ? ink.halo : ink.halo.opacity(0.75)
        return Button { open(.who) } label: {
            VStack(alignment: .leading, spacing: 5) {
                Text(line).lineSpacing(3)
                if !l.small.isEmpty { Text(l.small).font(self.strong ? .word(16) : .line(16)).lineSpacing(2) }
            }
            .multilineTextAlignment(.leading).foregroundStyle(ink.sky).frame(maxWidth: 330, alignment: .leading)
            // The camera keeps dark leaves from here. If some are here all the same, there is sky between them and the words.
            .background { RoundedRectangle(cornerRadius: 40).fill(ink.halo).padding(-14).blur(radius: 16).opacity(0.9 * game.dark).animation(.easeInOut(duration: 0.8), value: game.dark) }
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { reach = $0 }
            .shadow(color: round, radius: 1.5).shadow(color: round, radius: 5).shadow(color: round, radius: strong ? 6 : 14)
            .contentTransition(.opacity).animation(.easeInOut(duration: 0.5), value: l)
        }
        .buttonStyle(.plain).allowsHitTesting(shown && !l.name.isEmpty).accessibilityHidden(true)
        .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 26).padding(.trailing, 24).padding(.top, 10)
    }

    /// The few words at the lower edge, and below them the place from which the earth is pulled up.
    private var hand: some View {
        VStack(alignment: .leading, spacing: 26) {
            if !game.line.after.isEmpty { VStack(alignment: .leading, spacing: 10) { ForEach(game.line.after, id: \.self) { Text($0).font(.word(18)).lineSpacing(3) } }.frame(maxWidth: 330, alignment: .leading).padding(.horizontal, 14).accessibilityHidden(true) }
            few
        }
        .foregroundStyle(ink.paper).shadow(color: ink.foot.opacity(0.6), radius: 4)
        .padding(.horizontal, 12).padding(.top, 14).padding(.bottom, 4).frame(maxWidth: .infinity).contentShape(Rectangle())
        .animation(.easeInOut(duration: 0.25), value: game.offers)
        .simultaneousGesture(DragGesture(minimumDistance: 12).onChanged { game.touchedNow(); pulled = min(0, $0.translation.height) }
            .onEnded { if $0.predictedEndTranslation.height < -140 { open(.who) } else { settle() } })
        .disabled(!shown || giving)
    }
    private var few: some View {
        Wrapping(across: 6) {
            ForEach(game.offers, id: \.self) { w in
                Button { game.say(w) } label: { Text(Words.all.word(w, in: game.country)).font(.word()).fixedSize() }
                    .buttonStyle(WordStyle()).accessibilityLabel(Words.all.aloud(w, in: game.country)).transition(.opacity)
            }
            VisitWordsToTouch(visit: game.visit)
        }
    }
    /// A hand on an egg: light with a rim, like every small light in this world, and the egg is in the middle of it.
    private func light(_ size: CGSize, _ high: CGFloat, _ above: CGFloat) -> some View {
        let g = game.glow
        return ZStack { Circle().fill(Color(hex: "#ffe082").opacity(0.22)).frame(width: 384, height: 384); Circle().fill(Color(hex: "#ffecaa").opacity(0.26)).frame(width: 300, height: 300) }
            .scaleEffect(0.62 + 0.38 * g.z).opacity(min(1, g.z * 2)).position(x: g.x * size.width, y: g.y * high - above).allowsHitTesting(false).accessibilityHidden(true)
    }
    private var foot: some View {
        VStack { Spacer(); LinearGradient(colors: [ink.foot.opacity(0), ink.foot.opacity(strong ? 0.95 : 0.72)], startPoint: .top, endPoint: .bottom).frame(height: game.line.long ? 330 : 180) }.ignoresSafeArea().allowsHitTesting(false)
    }

    /// Does what the workflow wants to have pictures of.
    private func rehearse() async {
        guard let all = Asked.value("do") ?? Asked.value("page").map({ "page:" + $0 }) else { return }
        try? await Task.sleep(for: .seconds(4))
        for d in all.split(separator: ",") {
            switch d {
            case "call": game.say(.call)
            case "touch": game.say(.touch)
            case "give": game.say(.give)
            case "wind": game.say(.country)
            case "ball": game.say(.gift(.ball))
            case "fruit": game.say(.gift(.fruit))
            case "hold": game.say(.hold)
            case "knock": game.say(.knock)
            case "name": game.say(.nameIt)
            case "leave": game.say(.leave)
            case "marsh": game.go(to: "marsh")
            default: if d.hasPrefix("page:"), let p = Page(rawValue: String(d.dropFirst(5))) { open(p) }
            }
            try? await Task.sleep(for: .seconds(2))
        }
    }
}
