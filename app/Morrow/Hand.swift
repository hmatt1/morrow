// What is in the hand: a large leaf from below with what there is to give, and the place where somebody gets a name.
import MorrowCore
import SwiftUI

struct Leaf: View {
    let game: Game, wide: CGFloat
    /// What has just been given: it flies up to whoever gets it, and only then it is asked for.
    @State private var flies: Gift?
    @Environment(\.accessibilityReduceMotion) private var still

    private var gifts: [Gift] { game.offers.compactMap { if case .gift(let g) = $0 { g } else { nil } } }
    var body: some View {
        let s = game.soil, ink = Tint("#0b1a26"), l = gifts
        ZStack(alignment: .top) {
            LeafCut(part: 0).fill(Color(s.grass[1])); LeafCut(part: 1).fill(Color(s.grass[2].to(ink, 0.16))); LeafCut(part: 2).fill(Color(s.grass[2].to(ink, 0.4)))
            HStack(alignment: .top, spacing: 2) {
                ForEach(Array(l.enumerated()), id: \.element) { i, g in
                    Button { give(g) } label: {
                        VStack(spacing: 1) {
                            Drawn(game: game, shot: .gift(g), fits: true).frame(width: 92, height: 92).offset(y: flies == g ? -210 : 0).scaleEffect(flies == g ? 0.5 : 1).opacity(flies == g ? 0 : 1)
                            Text(Words.all.word(.gift(g), in: game.country)).font(.word(18)).lineLimit(1).minimumScaleFactor(0.5)
                        }.frame(width: 92).frame(minHeight: 120, alignment: .top).contentShape(Rectangle())
                    }.buttonStyle(.plain).offset(y: (CGFloat(i) - CGFloat(l.count - 1) / 2) * 3).accessibilityLabel(Words.all.aloud(.gift(g), in: game.country))
                }
            }.padding(.top, 30)
            VStack { Spacer(); Button { game.say(.back) } label: { Text(Words.all.word(.back, in: game.country)).font(.word(17)) }.buttonStyle(WordStyle(wide: 88)).accessibilityLabel(Words.all.aloud(.back, in: game.country)) }.padding(.bottom, 30)
        }
        .foregroundStyle(Color(s.paper)).frame(width: wide, height: 276)
    }
    private func give(_ g: Gift) {
        guard flies == nil else { return }
        if still { game.say(.gift(g)); return }
        withAnimation(.easeInOut(duration: 0.55)) { flies = g }
        Task { try? await Task.sleep(for: .milliseconds(520)); game.say(.gift(g)); flies = nil }
    }
}
/// The leaf, in three cuts: its rim, itself, and the darker part of it near by.
private struct LeafCut: Shape {
    let part: Int
    nonisolated func path(in r: CGRect) -> Path {
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x / 393 * r.width, y: r.minY + y / 290 * r.height) }
        return Path { p in
            switch part {
            case 0: p.move(to: at(-20, 290)); p.addLine(to: at(-20, 120)); p.addCurve(to: at(214, 46), control1: at(40, 62), control2: at(130, 40)); p.addCurve(to: at(413, 60), control1: at(300, 52), control2: at(360, 84)); p.addLine(to: at(413, 290))
            case 1: p.move(to: at(-20, 130)); p.addCurve(to: at(212, 56), control1: at(40, 72), control2: at(128, 50)); p.addCurve(to: at(413, 72), control1: at(300, 62), control2: at(358, 94)); p.addLine(to: at(413, 290)); p.addLine(to: at(-20, 290))
            default: p.move(to: at(-20, 236)); p.addCurve(to: at(140, 198), control1: at(30, 222), control2: at(80, 204)); p.addCurve(to: at(413, 172), control1: at(220, 190), control2: at(330, 200)); p.addLine(to: at(413, 290)); p.addLine(to: at(-20, 290))
            }
            p.closeSubpath()
        }
    }
}

/// The one question, before anybody is there: whether lives end here. Two answers, and neither of them is the better one.
struct FirstQuestion: View {
    let game: Game, ink: Ink
    var body: some View {
        let t = Pages.words, ask = t["start.ask"]
        VStack(alignment: .leading, spacing: 0) {
            Text(ask.first ?? "").font(.name(27)).accessibilityAddTraits(.isHeader); Text(ask.last ?? "").font(.line(21)).lineSpacing(4).padding(.top, 10).frame(maxWidth: 340, alignment: .leading)
            Spacer(minLength: 20)
            VStack(alignment: .leading, spacing: 18) {
                answer(t["start.whole"], false); answer(t["start.calm"], true); Text(t.one("start.stays")).font(.line(16))
            }.foregroundStyle(ink.paper).shadow(color: ink.foot.opacity(0.6), radius: 4).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 60).padding(.bottom, 14).background(LinearGradient(colors: [ink.foot.opacity(0), ink.foot.opacity(0.85)], startPoint: .top, endPoint: .bottom).padding(.horizontal, -26).ignoresSafeArea())
        }
        .foregroundStyle(ink.sky).shadow(color: ink.halo, radius: 2).shadow(color: ink.halo, radius: 8).padding(.horizontal, 26).padding(.top, 14)
    }
    private func answer(_ l: [String], _ calm: Bool) -> some View {
        Button { game.begin(calm: calm) } label: { VStack(alignment: .leading, spacing: 2) { Text(l.first ?? "").font(.name(25)); Text(l.last ?? "").font(.line(18)) }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: 56, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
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
            Text(t.one("name.ask")).font(.line())
            ZStack(alignment: .leading) {
                if name.isEmpty { Text(t.one("name.empty")).font(.title(88)).lineLimit(1).minimumScaleFactor(0.3).opacity(0.32).accessibilityHidden(true) }
                TextField("", text: $name).font(.title(name.count > 6 ? max(36, 560 / CGFloat(name.count)) : 88)).focused($writing).submitLabel(.done).autocorrectionDisabled().onSubmit(done).accessibilityLabel(t.one("name.ask"))
            }.frame(height: 108).padding(.leading, -3)
            Text(t.one(typed ? "name.while" : "name.hint")).font(.line(16))
            Spacer(minLength: 0)
            HStack(spacing: 20) {
                Button { game.named(nil) } label: { Text(t.one("name.later")).font(.word()) }.buttonStyle(WordStyle(wide: 110))
                Button(action: done) { Text(t.one("name.yes")).font(.word()) }.buttonStyle(WordStyle(wide: 110)).opacity(typed ? 1 : 0.5)
            }.foregroundStyle(ink.paper).frame(maxWidth: .infinity).padding(.top, 50).background(LinearGradient(colors: [ink.foot.opacity(0), ink.foot.opacity(0.78)], startPoint: .top, endPoint: .bottom).padding(.horizontal, -26))
        }
        .foregroundStyle(ink.sky).shadow(color: ink.halo, radius: 2).shadow(color: ink.halo, radius: 8).tint(Color(hex: "#e23a63")).padding(.horizontal, 26).padding(.top, 12)
        .onAppear { name = game.being?.name ?? ""; writing = true }.onChange(of: name) { _, n in if n.count > 18 { name = String(n.prefix(18)) }; game.listens() }.accessibilityAction(.escape) { game.named(nil) }
    }
    private func done() { let n = name.trimmingCharacters(in: .whitespacesAndNewlines); if n.isEmpty { writing = true } else { game.named(n) } }
}
