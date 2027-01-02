// The one question at the beginning, and the place where somebody gets a name.
import MorrowCore
import SwiftUI

/// The one question, before anybody is there: whether lives end here. Two answers, and neither of them is the better one.
struct FirstQuestion: View {
    let game: Game, ink: Ink
    var body: some View {
        let t = Pages.words
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 10) { Text(t.one("start.ask")).font(.plain(22, .heavy)).lineSpacing(2).accessibilityAddTraits(.isHeader); Text(t.one("start.stays")).font(.plain(17)) }.frame(maxWidth: 340, alignment: .leading)
                .foregroundStyle(ink.sky).shadow(color: ink.halo, radius: 2).shadow(color: ink.halo, radius: 8)
            Spacer(minLength: 20)
            VStack(spacing: 22) { answer(t["start.whole"], false); answer(t["start.calm"], true) }.padding(.bottom, 20)
        }
        .padding(.horizontal, 26).padding(.top, 14).dynamicTypeSize(...DynamicTypeSize.accessibility1) // so that question and answers are there together
    }
    private func answer(_ l: [String], _ calm: Bool) -> some View {
        WideCard(says: l.first ?? "", means: l.last ?? "", night: ink.night, game: game) { game.begin(calm: calm) }
    }
}

/// One large empty field. The world stays there while somebody thinks, and at each letter it listens.
struct Naming: View {
    let game: Game, ink: Ink
    /// Where the buttons begin, above the keyboard: the view sinks until all of it is above them.
    @Binding var above: CGFloat
    @State private var name = ""
    @FocusState private var writing: Bool

    var body: some View {
        let t = Pages.words, typed = !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .leading) {
                if name.isEmpty { Text(t.one("name.empty")).font(.title(88)).lineLimit(1).minimumScaleFactor(0.3).opacity(0.32).accessibilityHidden(true) }
                TextField("", text: $name).font(.title(name.count > 6 ? max(36, 560 / CGFloat(name.count)) : 88)).focused($writing).submitLabel(.done).autocorrectionDisabled().onSubmit(done).accessibilityLabel(t.aloud("name.ask"))
            }.frame(height: 108).padding(.leading, -3).foregroundStyle(ink.sky).shadow(color: ink.halo, radius: 2).shadow(color: ink.halo, radius: 8)
            Spacer(minLength: 0)
            HStack(spacing: 14) {
                Card(says: t.one("name.later"), night: ink.night, wide: 108, game: game) { game.named(nil) }
                Card(says: t.one("name.yes"), state: typed ? .there : .no, night: ink.night, wide: 108, game: game, act: done)
            }.dynamicTypeSize(...DynamicTypeSize.xxxLarge).onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { above = $0 }.frame(maxWidth: .infinity).padding(.bottom, 16)
        }
        .tint(Color(hex: "#e23a63")).padding(.horizontal, 26).padding(.top, 12)
        .onAppear { name = game.being?.name ?? ""; writing = true }.onChange(of: name) { _, n in if n.count > 18 { name = String(n.prefix(18)) }; game.listens() }.accessibilityAction(.escape) { game.named(nil) }
    }
    private func done() { let n = name.trimmingCharacters(in: .whitespacesAndNewlines); if n.isEmpty { writing = true } else { game.named(n) } }
}
