// The screen: the world from edge to edge, words in its sky, a few to touch at its lower edge, and the earth that can be pulled up from below.
import MorrowCore
import SwiftUI
import UIKit

/// Launch arguments, for the pictures the workflow takes: -moments, or -hour .5 -do touch,give -page days -words. With one of them nothing is read from
/// what was saved and nothing written, so that each picture begins alike.
enum Asked {
    private static let all = ProcessInfo.processInfo.arguments
    static func has(_ n: String) -> Bool { all.contains("-" + n) }
    static var anything: Bool { ["hour", "do", "page", "words"].contains(where: has) }
    static func value(_ n: String) -> String? { all.firstIndex(of: "-" + n).flatMap { $0 + 1 < all.count ? all[$0 + 1] : nil } }
}

@main struct MorrowApp: App {
    var body: some Scene {
        WindowGroup {
            if Asked.has("moments") { Color.black.ignoresSafeArea().task { await Game.takeMoments() } } else { Play() }
        }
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
    private var shown: Bool { game.ready && game.shown && game.page == nil }

    var body: some View {
        GeometryReader { space in
            let high: CGFloat = space.size.height + space.safeAreaInsets.top + space.safeAreaInsets.bottom, top: CGFloat = max(space.safeAreaInsets.top + 110, 198)
            // Whoever pulls at the lower edge pulls the ground up, and the country comes with it: the beast stands on the edge, and goes on living.
            let lift = min(460, max(120, game.feet * high - top - 50))
            ZStack(alignment: .top) {
                ink.halo.ignoresSafeArea()
                Stage(game: game).ignoresSafeArea().offset(y: game.page == nil ? max(-lift, min(0, pulled)) : min(0, pulled - lift)).animation(still ? nil : .easeInOut(duration: 0.9), value: game.feet)
                foot.opacity(shown ? 1 : 0).animation(.easeInOut(duration: 0.9), value: shown)
                VStack(spacing: 0) { sky; Spacer(minLength: 0) }.opacity(shown ? 1 : 0).animation(.easeInOut(duration: game.page == nil ? 0.9 : 0.25), value: shown)
                VStack(spacing: 0) { Spacer(minLength: 0); hand.opacity(shown ? 1 : 0).animation(.easeInOut(duration: 0.5), value: shown) }
                if game.page != nil { // the strip of world above the earth: a touch there goes back to it
                    Color.clear.contentShape(Rectangle()).frame(height: top).ignoresSafeArea().onTapGesture { close() }.accessibilityHidden(true)
                }
                Pages(game: game, page: game.page ?? last, ink: ink, close: close, pulled: { pulled = max(0, $0) }, let_go: { if $0 > 110 { close() } else { settle() } })
                    .frame(height: high - top + 40).offset(y: (game.page == nil ? high + 2 + min(0, pulled) : top + max(0, pulled)) - space.safeAreaInsets.top)
                    .opacity(game.page == nil && pulled == 0 && still ? 0 : 1).accessibilityHidden(game.page == nil)
                if let t = game.trouble { Text(t).font(.line(17)).foregroundStyle(ink.sky).padding(30).frame(maxHeight: .infinity) }
            }
        }
        .statusBarHidden().persistentSystemOverlays(.hidden).defersSystemGestures(on: .bottom)
        .task {
            if Asked.has("words") { game.choices.allWords = true }
            game.begin(); await rehearse()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in game.scarce() }
        .onChange(of: phase) { _, now in if now == .active { game.back() } else if now == .background || now == .inactive { game.left() } }
        .onChange(of: game.page) { _, now in if let now { last = now } }
    }

    private func open(_ p: Page) { withAnimation(still ? nil : .spring(response: 0.5, dampingFraction: 0.88)) { game.page = p; pulled = 0 } }
    private func close() { withAnimation(still ? nil : .spring(response: 0.42, dampingFraction: 0.95)) { game.page = nil; pulled = 0 } }
    private func settle() { withAnimation(still ? nil : .spring(response: 0.35, dampingFraction: 0.9)) { pulled = 0 } }

    /// Its name and what it does. Touching that opens who it is, as pulling up does.
    private var sky: some View {
        var line = AttributedString(game.name), rest = AttributedString(" " + game.says); line.swiftUI.font = Font.name(); rest.swiftUI.font = Font.line(); line.append(rest)
        let strong = contrast == .increased || ink.night, round = strong ? ink.halo : ink.halo.opacity(0.75)
        return Button { open(.who) } label: {
            VStack(alignment: .leading, spacing: 5) {
                Text(line).lineSpacing(3)
                Text(game.small).font(.line(16))
            }
            .multilineTextAlignment(.leading).foregroundStyle(ink.sky).frame(maxWidth: 330, alignment: .leading)
            .shadow(color: round, radius: 1.5).shadow(color: round, radius: 5).shadow(color: round, radius: strong ? 6 : 14)
            .contentTransition(.opacity).animation(.easeInOut(duration: 0.5), value: game.says)
        }
        .buttonStyle(.plain).disabled(!shown).accessibilityHidden(true)
        .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 26).padding(.trailing, 24).padding(.top, 10)
    }

    /// The few words at the lower edge, and below them the place from which the earth is pulled up.
    private var hand: some View {
        Rows(across: 6) {
            ForEach(game.offers, id: \.self) { w in
                Button { game.say(w) } label: { Text(Words.all.word(w, in: game.country)).font(.word()).fixedSize() }
                    .buttonStyle(WordStyle()).accessibilityLabel(Words.all.aloud(w, in: game.country)).transition(.opacity)
            }
        }
        .foregroundStyle(ink.paper).shadow(color: ink.foot.opacity(0.6), radius: 4)
        .padding(.horizontal, 12).padding(.top, 14).padding(.bottom, 4).frame(maxWidth: .infinity).contentShape(Rectangle())
        .animation(.easeInOut(duration: 0.25), value: game.offers)
        .simultaneousGesture(DragGesture(minimumDistance: 12).onChanged { game.touchedNow(); pulled = min(0, $0.translation.height) }
            .onEnded { if $0.predictedEndTranslation.height < -140 { open(.who) } else { settle() } })
        .disabled(!shown)
    }
    private var foot: some View {
        VStack { Spacer(); LinearGradient(colors: [ink.foot.opacity(0), ink.foot.opacity(contrast == .increased ? 0.95 : 0.72)], startPoint: .top, endPoint: .bottom).frame(height: 180) }.ignoresSafeArea().allowsHitTesting(false)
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
            default: if d.hasPrefix("page:"), let p = Page(rawValue: String(d.dropFirst(5))) { open(p) }
            }
            try? await Task.sleep(for: .seconds(2))
        }
    }
}
