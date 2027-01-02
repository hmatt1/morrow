// The one question at the beginning, and the place where somebody gets a name.
import MorrowCore
import SwiftUI

/// The one question, before anybody is there: whether lives end here. Two answers, and neither of them is the better one.
struct FirstQuestion: View {
    let game: Game, ink: Ink
    var body: some View {
        let t = Pages.words, ask = t["start.ask"]
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) { Text(ask.first ?? "").font(.name(27)).accessibilityAddTraits(.isHeader); Text(ask.last ?? "").font(.line(21)).lineSpacing(4).padding(.top, 10).frame(maxWidth: 340, alignment: .leading) }
                .foregroundStyle(ink.sky).shadow(color: ink.halo, radius: 2).shadow(color: ink.halo, radius: 8)
            Spacer(minLength: 20)
            VStack(alignment: .leading, spacing: 18) {
                answer(t["start.whole"], false); answer(t["start.calm"], true); Text(t.one("start.stays")).font(.line(16)).foregroundStyle(ink.paper)
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 60).padding(.bottom, 14).background(LinearGradient(colors: [ink.foot.opacity(0), ink.foot.opacity(0.85)], startPoint: .top, endPoint: .bottom).padding(.horizontal, -26).ignoresSafeArea())
        }
        .padding(.horizontal, 26).padding(.top, 14)
    }
    private func answer(_ l: [String], _ calm: Bool) -> some View {
        WideCard(says: l.first ?? "", means: l.last ?? "", night: ink.night, game: game) { game.begin(calm: calm) }
    }
}

/// What is it called? It can't say. The world stays there while somebody thinks.
struct Naming: View {
    let game: Game, ink: Ink
    @State private var name = ""
    @FocusState private var writing: Bool

    var body: some View {
        let t = Pages.words, typed = !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text(t.one("name.ask")).font(.line())
                ZStack(alignment: .leading) {
                    if name.isEmpty { Text(t.one("name.empty")).font(.title(88)).lineLimit(1).minimumScaleFactor(0.3).opacity(0.32).accessibilityHidden(true) }
                    TextField("", text: $name).font(.title(name.count > 6 ? max(36, 560 / CGFloat(name.count)) : 88)).focused($writing).submitLabel(.done).autocorrectionDisabled().onSubmit(done).accessibilityLabel(t.one("name.ask"))
                }.frame(height: 108).padding(.leading, -3)
                Text(t.one(typed ? "name.while" : "name.hint")).font(.line(16))
            }.foregroundStyle(ink.sky).shadow(color: ink.halo, radius: 2).shadow(color: ink.halo, radius: 8)
            Spacer(minLength: 0)
            HStack(spacing: 14) {
                Card(says: t.one("name.later"), night: ink.night, wide: 108, game: game) { game.named(nil) }
                Card(says: t.one("name.yes"), state: typed ? .there : .no, night: ink.night, wide: 108, game: game, act: done)
            }.frame(maxWidth: .infinity).padding(.bottom, 20)
        }
        .tint(Color(hex: "#e23a63")).padding(.horizontal, 26).padding(.top, 12)
        .onAppear { name = game.being?.name ?? ""; writing = true }.onChange(of: name) { _, n in if n.count > 18 { name = String(n.prefix(18)) }; game.listens() }.accessibilityAction(.escape) { game.named(nil) }
    }
    private func done() { let n = name.trimmingCharacters(in: .whitespacesAndNewlines); if n.isEmpty { writing = true } else { game.named(n) } }
}
