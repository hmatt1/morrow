// The quiet pages. They are written on the earth under the grass, which one pulls up from below and lets sink again: one flat color, its upper edge cut
// like blades, and the world goes on above it. No boxes and no lists; what there is to touch is a word.
import MorrowCore
import SwiftUI

enum Page: String, CaseIterable, Identifiable {
    case who, days, family, elsewhere, settings
    var id: String { rawValue }
}

/// The upper edge of the earth: blades of grass, cut from paper.
struct Blades: Shape {
    var seed: UInt32, high: CGFloat, wide: CGFloat = 13
    func path(in r: CGRect) -> Path {
        var c = Chance(seed), p = Path(), x = r.minX - 10; let y = r.minY + high
        p.move(to: CGPoint(x: x, y: r.maxY)); p.addLine(to: CGPoint(x: x, y: y))
        while x < r.maxX + 10 {
            let w = wide * c.next(0.6, 1.3), h = high * c.next(0.35, 1), lean = w * c.next(0.1, 1.5)
            p.addQuadCurve(to: CGPoint(x: x + lean + w / 2, y: y - h), control: CGPoint(x: x + w * 0.1, y: y - h * 0.55)); p.addQuadCurve(to: CGPoint(x: x + w, y: y + 1), control: CGPoint(x: x + w * 0.85, y: y - h * 0.4)); x += w
        }
        p.addLine(to: CGPoint(x: x, y: r.maxY)); p.closeSubpath(); return p
    }
}

/// A piece of paper that somebody has cut by hand: four corners, none of them quite right.
struct Cut: Shape {
    var seed: UInt32
    func path(in r: CGRect) -> Path {
        var c = Chance(seed); _ = c.next(); func o() -> CGFloat { c.next(0, 7) }
        return Path { p in p.move(to: CGPoint(x: r.minX + o(), y: r.minY + o())); p.addLine(to: CGPoint(x: r.maxX - o(), y: r.minY + o())); p.addLine(to: CGPoint(x: r.maxX - o(), y: r.maxY - o())); p.addLine(to: CGPoint(x: r.minX + o(), y: r.maxY - o())); p.closeSubpath() }
    }
}

struct Pages: View {
    let game: Game, page: Page, ink: Ink, close: () -> Void
    /// How far it has been pulled down, while a finger pulls and once it lets go.
    let pulled: (CGFloat) -> Void, let_go: (CGFloat) -> Void
    private var being: Being? { game.seen.beings.first }
    private var name: String { being?.name ?? "Somebody" }

    var body: some View {
        ZStack(alignment: .top) {
            Blades(seed: 5, high: 46, wide: 17).fill(ink.far)
            Blades(seed: 9, high: 38, wide: 14).fill(ink.grass).offset(y: 14)
            Blades(seed: 2, high: 30, wide: 12).fill(ink.earth).offset(y: 30)
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) { content }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 26).padding(.top, 20).padding(.bottom, 30)
                }
                .scrollIndicators(.hidden).id(page)
                // What goes on further down sinks into the earth, and isn't cut off.
                .mask(VStack(spacing: 0) { Rectangle(); LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: 44) })
                .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.y + $0.contentInsets.top }) { _, y in if y < -84, game.page != nil { close() } }
                words
            }.padding(.top, 62)
        }
        .foregroundStyle(ink.paper).environment(\.colorScheme, .dark).accessibilityAction(.escape) { close() }
    }

    /// The other pages, where a thumb is, and the way back.
    private var words: some View {
        Rows(across: 0) {
            ForEach(Page.allCases) { p in
                Button { game.page = p } label: { Text(title(p)).font(p == page ? .name(17) : .word(17)).foregroundStyle(p == page ? ink.paper : ink.faint).fixedSize() }
                    .buttonStyle(WordStyle(wide: 44, beside: 6)).accessibilityAddTraits(p == page ? .isSelected : [])
            }
            Button(action: close) { Text("Back").font(.word(17)).foregroundStyle(ink.faint).fixedSize() }.buttonStyle(WordStyle(wide: 44, beside: 6)).accessibilityLabel("Back to the grass")
        }
        .padding(.horizontal, 8).padding(.top, 6).padding(.bottom, 76).frame(maxWidth: .infinity).contentShape(Rectangle())
        .simultaneousGesture(DragGesture(minimumDistance: 12).onChanged { pulled($0.translation.height) }.onEnded { let_go($0.predictedEndTranslation.height) })
    }
    private func title(_ p: Page) -> String { switch p { case .who: name; case .days: "Days"; case .family: "Family"; case .elsewhere: "Elsewhere"; case .settings: "Settings" } }

    @ViewBuilder private var content: some View {
        switch page {
        case .who: Who(game: game, ink: ink)
        case .days: Days(game: game, ink: ink)
        case .family: Family(game: game, ink: ink, name: name)
        case .elsewhere: Countries(game: game, ink: ink)
        case .settings: Settings(game: game, ink: ink)
        }
    }
}

/// A picture of it, drawn as it was then, on a piece of paper.
private struct Picture: View {
    let game: Game, shot: Game.Shot, seed: UInt32, ink: Ink, says: String
    var round = false
    var body: some View {
        ZStack { ink.grass; if let i = game.pictures[shot.key] { Image(uiImage: i).resizable().scaledToFill().transition(.opacity) } }
            .aspectRatio(CGFloat(shot.wide) / CGFloat(shot.high), contentMode: .fit).clipShape(round ? AnyShape(Circle()) : AnyShape(Cut(seed: seed))).animation(.easeOut(duration: 0.4), value: game.pictures[shot.key] != nil)
            .onAppear { game.want(shot) }.accessibilityElement().accessibilityLabel(says).accessibilityAddTraits(.isImage)
    }
}

// Who it is.

private struct Who: View {
    let game: Game, ink: Ink
    @State private var name = ""
    @FocusState private var writing: Bool
    var body: some View {
        if let b = game.seen.beings.first {
            TextField("Name", text: $name).font(.title()).submitLabel(.done).autocorrectionDisabled().focused($writing).tint(ink.far)
                .onAppear { name = b.name ?? "" }.onSubmit { game.call(it: name) }.onChange(of: writing) { _, w in if !w { game.call(it: name) } }
                .accessibilityHint("Write another name to call it that")
            Text(Words.all.age(b, now: game.seen.now)).font(.line(19)).foregroundStyle(ink.faint).padding(.bottom, 20)
            Picture(game: game, shot: .init(key: "who \(game.hour)", action: "Action_RunToMeet", place: "PlaceKind_Clearing", hour: game.hour, wide: 1020, high: 900), seed: 12, ink: ink, says: "\(b.name ?? "It"), looking at you").padding(.bottom, 24)
            VStack(alignment: .leading, spacing: 14) { ForEach(Words.all.become(b), id: \.self) { Text($0).font(.line(21)).lineSpacing(3) } }
        }
    }
}

// Its days, the latest first.

private struct Days: View {
    let game: Game, ink: Ink
    var body: some View {
        Text("Its days").font(.title()).padding(.bottom, 18).accessibilityAddTraits(.isHeader)
        let all = (game.seen.beings.first?.experiences ?? []).reversed().filter { Words.all.day($0) != nil }
        LazyVStack(alignment: .leading, spacing: 34) {
            ForEach(Array(all.enumerated()), id: \.offset) { i, e in
                let left = i % 2 == 0, h = game.light(at: e.at)
                VStack(alignment: .leading, spacing: 8) {
                    Picture(game: game, shot: .init(key: "\(e.at) \(e.event)", action: e.event.hasPrefix("Action_") ? e.event : nil, place: e.place, hour: h, wide: 840, high: 600), seed: UInt32(i + 3), ink: ink, says: Words.all.day(e) ?? "")
                        .padding(left ? .trailing : .leading, 46)
                    Text(Words.all.day(e) ?? "").font(.line(21)).lineSpacing(3)
                    Text(Words.all.ago(e.at, now: game.seen.now) + ", " + Words.all.place(e.place)).font(.line(16)).foregroundStyle(ink.faint)
                }
            }
        }
    }
}

// The family: one branch for now, with somebody on it, and room.

private struct Family: View {
    let game: Game, ink: Ink, name: String
    var body: some View {
        Text("The family").font(.title()).padding(.bottom, 10).accessibilityAddTraits(.isHeader)
        ZStack {
            Branch().fill(ink.grass)
            Picture(game: game, shot: .init(key: "family", action: "Action_RunToMeet", place: "PlaceKind_Clearing", hour: 0, wide: 600, high: 600), seed: 4, ink: ink, says: name, round: true).frame(width: 176).offset(x: -46, y: 26)
            Circle().strokeBorder(ink.faint, style: StrokeStyle(lineWidth: 1.5, dash: [3, 7])).frame(width: 74).offset(x: 112, y: -66).accessibilityHidden(true)
            Circle().strokeBorder(ink.faint, style: StrokeStyle(lineWidth: 1.5, dash: [3, 7])).frame(width: 52).offset(x: 62, y: -124).accessibilityHidden(true)
        }.frame(maxWidth: .infinity).frame(height: 330).padding(.bottom, 12)
        Text("Nobody knows who came before \(name). There was an egg in the long grass, and it was warm.").font(.line(21)).lineSpacing(3).padding(.bottom, 14)
        Text("Whoever comes after it will sit here, too.").font(.line(21)).lineSpacing(3)
    }
}
private struct Branch: Shape {
    func path(in r: CGRect) -> Path {
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height) }
        return Path { p in
            p.move(to: at(-0.1, 0.86)); p.addCurve(to: at(0.62, 0.42), control1: at(0.2, 0.84), control2: at(0.46, 0.68)); p.addCurve(to: at(0.66, 0.12), control1: at(0.66, 0.34), control2: at(0.67, 0.22))
            p.addCurve(to: at(0.68, 0.38), control1: at(0.69, 0.22), control2: at(0.7, 0.3)); p.addCurve(to: at(0.86, 0.32), control1: at(0.74, 0.37), control2: at(0.8, 0.36)); p.addCurve(to: at(0.66, 0.5), control1: at(0.8, 0.43), control2: at(0.73, 0.47))
            p.addCurve(to: at(-0.1, 0.97), control1: at(0.5, 0.8), control2: at(0.26, 0.95)); p.closeSubpath()
        }
    }
}

// Elsewhere: the other countries, each a strip of its own sky and land.

private struct Countries: View {
    let game: Game, ink: Ink
    var body: some View {
        Text("Elsewhere").font(.title()).padding(.bottom, 4).accessibilityAddTraits(.isHeader)
        Text("There are other places. One of them is where you are.").font(.line(19)).foregroundStyle(ink.faint).lineSpacing(3).padding(.bottom, 20)
        VStack(spacing: 14) {
            ForEach(Array(Elsewhere.all.enumerated()), id: \.element.id) { i, e in
                let here = e.id == game.country, on = Color.ink(on: e.colors["sky"] ?? "#888888")
                ZStack(alignment: .topLeading) {
                    Strip(country: e, seed: UInt32(i + 1))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(e.name).font(.name(22)); Text(here ? "You are here." : e.line).font(.line(16)).lineSpacing(1)
                    }.foregroundStyle(on).padding(.leading, 18).padding(.top, 15).padding(.trailing, 96).padding(.bottom, 62)
                }
                .frame(maxWidth: .infinity, minHeight: 148, alignment: .topLeading).clipShape(Cut(seed: UInt32(i * 7 + 2))).padding(.horizontal, here ? -10 : 0).accessibilityElement(children: .combine)
            }
        }
    }
}
private struct Strip: View {
    let country: Elsewhere, seed: UInt32
    var body: some View {
        Canvas { g, size in
            func color(_ n: String) -> GraphicsContext.Shading { .color(Color(hex: country.colors[n] ?? "#888888")) }
            var c = Chance(seed &* 977); _ = c.next(); let w = size.width, h = size.height
            g.fill(Path(CGRect(origin: .zero, size: size)), with: color("sky")); g.fill(Path(CGRect(x: 0, y: h * 0.62, width: w, height: h)), with: color("low"))
            let r = h * c.next(0.1, 0.16), x = w - h * c.next(0.24, 0.42), y = h * c.next(0.22, 0.52); g.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: color("disc"))
            // Three lines of land, one behind the other, each country with a shape of its own: round, pointed or flat on top.
            for (n, name) in ["far", "ground2", "ground"].enumerated() {
                let low = h * (0.74 + 0.1 * CGFloat(n)), high = h * (0.17 - 0.03 * CGFloat(n)), a = c.next(0, 6), f = c.next(1.2, 2.6), kind = Int(seed) % 3; var p = Path(); p.move(to: CGPoint(x: 0, y: h))
                for i in 0...120 {
                    let u = CGFloat(i) / 120, s = sin(Double(u) * 6.283 * f / 2 + a), v = kind == 0 ? s : kind == 1 ? abs(s) * 2 - 1 : max(-1, min(0.5, s * 1.9))
                    p.addLine(to: CGPoint(x: u * w, y: low - high * CGFloat(v) * 0.5))
                }
                p.addLine(to: CGPoint(x: w, y: h)); p.closeSubpath(); g.fill(p, with: color(name))
            }
        }.accessibilityHidden(true)
    }
}

// Settings: sentences that are so, or not.

private struct Settings: View {
    @Bindable var game: Game
    let ink: Ink
    @State private var letters = false
    var body: some View {
        Text("Settings").font(.title()).padding(.bottom, 14).accessibilityAddTraits(.isHeader)
        say("All words are always there", "For playing without gestures. Otherwise only what fits the moment.", $game.choices.allWords)
        say("Words stay", "Otherwise they go when nobody touches anything.", $game.choices.wordsStay)
        say("The camera keeps still", "It doesn’t drift by itself. Less motion in the phone’s settings does the same.", $game.choices.calm)
        say("There is sound", "The wind, the grass, and a bird far off. The ring switch turns it off as well.", $game.choices.sound)
        say("Hands can feel it", "When you touch it, when you call, and when it answers.", $game.choices.touch)
        if game.unsaved { Text("What happens here can\u{2019}t be written down just now. The phone may be full.").font(.line(18)).lineSpacing(3).padding(.top, 20) }
        Text("Small Strange Beasts is free, and everybody may see how it is made. Nothing you do here leaves this phone.").font(.line(18)).foregroundStyle(ink.faint).lineSpacing(3).padding(.top, 26)
        Button { letters.toggle() } label: { Text("The letters are Fraunces, under the Open Font License.").font(.line(18)).foregroundStyle(ink.faint).multilineTextAlignment(.leading).lineSpacing(3).frame(minHeight: 44, alignment: .leading) }.buttonStyle(.plain).padding(.top, 8)
        if letters { Text(Self.license).font(.footnote).foregroundStyle(ink.faint).padding(.top, 8) }
    }
    private func say(_ what: String, _ why: String, _ on: Binding<Bool>) -> some View {
        Button { on.wrappedValue.toggle() } label: {
            HStack(alignment: .firstTextBaseline, spacing: 18) {
                VStack(alignment: .leading, spacing: 3) { Text(what).font(.line(21)); Text(why).font(.line(16)).foregroundStyle(ink.faint).lineSpacing(2) }.multilineTextAlignment(.leading)
                Spacer(minLength: 0); Text(on.wrappedValue ? "Yes" : "No").font(on.wrappedValue ? .name(21) : .line(21)).foregroundStyle(on.wrappedValue ? ink.paper : ink.faint)
            }.padding(.vertical, 12).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityElement(children: .ignore).accessibilityLabel(what).accessibilityHint(why).accessibilityValue(on.wrappedValue ? "Yes" : "No").accessibilityAddTraits(.isToggle)
    }
    private static let license = Bundle.main.url(forResource: "OFL", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
}
