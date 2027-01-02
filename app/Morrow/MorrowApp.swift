// The screen: the world from edge to edge, a name in its sky, a few buttons at its lower edge, and the earth that can be pulled up from below.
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
    /// The world is in front: nobody reads a page, writes a name, or is asked.
    private var usable: Bool { game.ready && game.page == nil && !game.naming && !game.asking }
    /// Where they begin, in points from the top.
    @State private var above: CGFloat = 0
    /// The same for the two while it gets a name, and by how much the picture stands higher then.
    @State private var aboveName: CGFloat = 0
    private static let raised: CGFloat = 150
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
                    Stage(game: game).ignoresSafeArea().offset(y: game.naming ? -Self.raised : up ? min(0, pulled - lift) - dug : max(-lift, min(0, pulled))).animation(still ? nil : .easeInOut(duration: 0.9), value: game.feet).animation(still ? nil : .easeInOut(duration: 0.4), value: game.naming)
                    light(space.size, high, space.safeAreaInsets.top)
                    if usable { VisitTargets(visit: game.visit, size: space.size, high: high, above: space.safeAreaInsets.top, feels: game.choices.touch) }
                    hint(space.size, high, space.safeAreaInsets.top).opacity(usable ? 1 : 0)
                    VStack(spacing: 0) { sky; Spacer(minLength: 0) }.opacity(usable ? 1 : 0).animation(.easeInOut(duration: up ? 0.25 : 0.9), value: usable)
                    VStack(spacing: 0) { Spacer(minLength: 0); hand(space.size.width).padding(.bottom, max(6, 26 - space.safeAreaInsets.bottom)).opacity(usable ? 1 : 0).animation(.easeInOut(duration: 0.4), value: usable) }
                    Underground(game: game, page: game.page ?? last, wide: space.size.width, top: top, close: close, dug: $dug)
                        .id(times).ignoresSafeArea().offset(y: up ? max(0, pulled) : high + 2 - top + min(0, pulled)).opacity(!up && pulled == 0 && still ? 0 : 1).allowsHitTesting(up).accessibilityHidden(!up)
                    VStack(spacing: 0) { Spacer(minLength: 0); Ways(game: game, page: game.page ?? last, below: space.safeAreaInsets.bottom, close: close, pulled: { pulled = max(0, $0) }, let_go: { if $0 > 110 { close() } else { settle() } }) }
                        .ignoresSafeArea().offset(y: up ? 0 : 460).allowsHitTesting(up).accessibilityHidden(!up)
                    if let t = game.trouble { Text(t).font(.line(17)).foregroundStyle(ink.sky).padding(30).frame(maxHeight: .infinity) }
                }
                .onChange(of: [above, high, game.pushes.isEmpty ? 0 : 1, game.naming ? aboveName : 0], initial: true) { _, _ in
                    let from: CGFloat = game.naming ? (aboveName > 0 ? aboveName + Self.raised : high) : game.pushes.isEmpty || above <= 0 ? high : above; game.buttonsFrom = min(1, max(0.5, from / high))
                }
                .onChange(of: [reach, high, game.naming ? 1 : 0], initial: true) { _, _ in game.wordsReach = min(0.6, game.naming ? (space.safeAreaInsets.top + 190 + Self.raised) / high : reach / high) }
            }.ignoresSafeArea(.keyboard)
            if game.naming { Naming(game: game, ink: ink, above: $aboveName).transition(.opacity) }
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

    /// Its name. One line in its place if something is wrong, and more only at a goodbye (WORDS.md). Touching it opens who it is, as pulling up does.
    private var sky: some View {
        let l = game.line, heavy = strong || ink.night, round = l.long ? Color.clear : heavy ? ink.halo : ink.halo.opacity(0.75), small = Font.plain(17, strong ? .heavy : .bold)
        return Button { open(.who) } label: {
            VStack(alignment: .leading, spacing: 7) {
                if !l.name.isEmpty { Text(l.name).font(.name(32)) }
                if !l.says.isEmpty { Text(l.says).font(.plain(l.long ? 28 : 22, .heavy)).lineSpacing(2) }
                if !l.small.isEmpty { Text(l.small).font(small).lineSpacing(3) }
                ForEach(l.after, id: \.self) { Text($0).font(small).lineSpacing(3).padding(.top, 3) }
            }
            .multilineTextAlignment(.leading).foregroundStyle(l.long ? Color(hex: "#123f48") : ink.sky).frame(maxWidth: 330, alignment: .leading)
            // A goodbye is on paper, so that it can be read in front of everything. It has no edge like a button.
            .padding(l.long ? 18 : 0).background { if l.long { RoundedRectangle(cornerRadius: 26).fill(Color(hex: ink.night ? "#f1e3c0" : "#fff6dc")) } }
            // The camera keeps dark leaves from here. If some are here all the same, there is sky between them and the words.
            .background { RoundedRectangle(cornerRadius: 40).fill(ink.halo).padding(-14).blur(radius: 16).opacity(l.isEmpty || l.long ? 0 : 0.9 * game.dark).animation(.easeInOut(duration: 0.8), value: game.dark) }
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { reach = $0 }
            .shadow(color: round, radius: 1.5).shadow(color: round, radius: 5).shadow(color: round, radius: heavy ? 6 : 14)
            .contentTransition(.opacity).animation(.easeInOut(duration: 0.5), value: l)
        }
        .buttonStyle(.plain).allowsHitTesting(usable && !l.isEmpty && !l.long && game.visit.line == nil).accessibilityHidden(true)
        .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, game.line.long ? 14 : 26).padding(.trailing, game.line.long ? 14 : 24).padding(.top, 10)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2) // even the longest goodbye ends above the buttons
    }

    /// The buttons at the lower edge, and below them the place from which the earth is pulled up.
    private func hand(_ wide: CGFloat) -> some View {
        Buttons(game: game, night: ink.night, wide: wide).onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { above = $0 }
        .padding(.horizontal, 12).padding(.top, 14).padding(.bottom, 4).frame(maxWidth: .infinity).contentShape(Rectangle())
        .animation(.easeInOut(duration: 0.25), value: game.pushes.map(\.what))
        .simultaneousGesture(DragGesture(minimumDistance: 12).onChanged { pulled = min(0, $0.translation.height) }
            .onEnded { if $0.predictedEndTranslation.height < -140 { open(.who) } else { settle() } })
        .disabled(!usable)
    }
    /// A hand on an egg: light with a rim, like every small light in this world, and the egg is in the middle of it.
    private func light(_ size: CGSize, _ high: CGFloat, _ above: CGFloat) -> some View {
        let h = game.hint, g = game.glow.z > 0 ? game.glow : SIMD3(h?.x ?? 0, h?.y ?? 0, h?.light ?? 0)
        return ZStack { Circle().fill(Color(hex: "#ffe082").opacity(0.22)).frame(width: 384, height: 384); Circle().fill(Color(hex: "#ffecaa").opacity(0.26)).frame(width: 300, height: 300) }
            .scaleEffect(0.62 + 0.38 * g.z).opacity(min(1, g.z * 2)).position(x: g.x * size.width, y: g.y * high - above).allowsHitTesting(false).accessibilityHidden(true)
    }
    /// Nobody has touched the egg for a while: a paper hand comes up from the lower edge, and shows what one can do with it (Hint.swift).
    private func hint(_ size: CGSize, _ high: CGFloat, _ above: CGFloat) -> some View {
        let h = game.hint, seen: Double = h?.come ?? 0, come: CGFloat = still ? 1 : CGFloat(seen), knock: CGFloat = CGFloat(h?.knock ?? 0)
        // From below the lower edge onto the egg. With less motion it is there, and goes, without coming up.
        let egg: CGFloat = CGFloat(h?.y ?? 0.6) * high + 42, below: CGFloat = high + 120, x: CGFloat = CGFloat(h?.x ?? 0.5) * size.width, y: CGFloat = below + (egg - below) * come, there: Double = h == nil ? 0 : still ? seen : 1
        return ZStack { if game.being?.hatched == nil, game.pushes.isEmpty { Drawn(game: game, shot: .gift(.warmth), fits: true) } }.frame(width: 210, height: 210).scaleEffect(1 - 0.1 * knock, anchor: .bottom)
            .position(x: x, y: y - above).opacity(there).allowsHitTesting(false).accessibilityHidden(true)
    }

    /// Does what the workflow wants to have pictures of.
    private func rehearse() async {
        guard let all = Asked.value("do") ?? Asked.value("page").map({ "page:" + $0 }) else { return }
        try? await Task.sleep(for: .seconds(4))
        for d in all.split(separator: ",") {
            switch d {
            case "call": game.say(.call)
            case "touch": game.say(.touch)
            case "give", "feed": if let p = game.pushes.first(where: { $0.what == .feed }) { game.push(p) }
            case "help": if let p = game.pushes.first(where: \.isHelp) { game.push(p) }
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
