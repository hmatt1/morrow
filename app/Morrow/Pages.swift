// The quiet pages. There are none: there is the country, and the ground under it. Whoever pulls at the lower edge pulls the ground up, and the country
// comes with it. Below is what is in the earth, and deeper means longer ago. By the design of wild/pages in the web version. Everything in them
// comes from life; what it doesn't know yet isn't there.
import MorrowCore
import SwiftUI
import UIKit

enum Page: String, CaseIterable, Identifiable {
    case who, days, family, elsewhere, settings
    var id: String { rawValue }
}

/// What all of them need.
@MainActor struct Dig {
    let game: Game, soil: Soil, wide: CGFloat
    var text: Pages { Pages.words }
    var name: String { game.being?.name ?? text.one("nobody") }
    /// Measured for a picture 393 wide, in the middle of this one.
    func middle(_ x: CGFloat) -> CGFloat { (wide - 393) / 2 + x }
}

struct Underground: View {
    let game: Game, page: Page, wide: CGFloat, top: CGFloat, close: () -> Void
    /// How far down somebody has dug: the country goes up with it.
    @Binding var dug: CGFloat
    @State private var place = ScrollPosition(edge: .top)

    var body: some View {
        let d = Dig(game: game, soil: game.soil, wide: wide)
        ScrollView {
            VStack(spacing: 0) {
                Color.clear.frame(height: top).contentShape(Rectangle()).onTapGesture { close() }.accessibilityElement().accessibilityLabel("Back up to the grass").accessibilityAddTraits(.isButton)
                EdgeOfGround(kind: Earth.edge(of: game.country), soil: d.soil, wide: wide)
                VStack(alignment: .leading, spacing: 0) {
                    Group { switch page {
                    case .who: WhoItIs(d: d)
                    case .days: ItsDays(d: d)
                    case .family: TheFamily(d: d)
                    case .elsewhere: ElsewherePage(d: d, close: close)
                    case .settings: AsYouLikeIt(d: d, game: game)
                    } }
                    // And on below that, for whoever pulls further than there is anything.
                    Color.clear.frame(height: 130).background(alignment: .top) { Color(d.soil.deep).frame(height: 1400) }
                }.background(Color(d.soil.earth))
            }
        }
        .scrollIndicators(.hidden).scrollPosition($place).id(page)
        .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.y + $0.contentInsets.top }) { _, y in dug = max(0, y); if y < -84, game.page != nil { close() } }
        .onAppear { dug = 0; if let y = Asked.value("deep").flatMap(Double.init) { Task { try? await Task.sleep(for: .seconds(2)); place.scrollTo(y: y) } } }
        .foregroundStyle(Color(d.soil.paper)).environment(\.colorScheme, .dark).accessibilityAction(.escape) { close() }
    }
}

/// The other pages, where a thumb is, and the way up. Pulling it down lets the ground sink.
struct Ways: View {
    let game: Game, page: Page, below: CGFloat, close: () -> Void, pulled: (CGFloat) -> Void, let_go: (CGFloat) -> Void
    var body: some View {
        let soil = game.soil, t = Pages.words
        Wrapping(across: 0) {
            ForEach(Page.allCases) { p in
                Button { game.page = p } label: { Text(title(p)).font(p == page ? .name(17) : .word(17)).foregroundStyle(Color(p == page ? soil.paper : soil.faint)).fixedSize() }
                    .buttonStyle(WordStyle(wide: 44, beside: 6)).accessibilityAddTraits(p == page ? .isSelected : [])
            }
            Button(action: close) { Text(t.one("nav.up")).font(.word(17)).foregroundStyle(Color(soil.paper)).fixedSize() }.buttonStyle(WordStyle(wide: 44, beside: 6)).accessibilityLabel("Back up to the grass")
        }
        .padding(.horizontal, 8).padding(.top, 6).padding(.bottom, max(8, below - 6)).frame(maxWidth: .infinity).background(RowEdge().fill(Color(soil.deep))).contentShape(Rectangle())
        .simultaneousGesture(DragGesture(minimumDistance: 12).onChanged { pulled($0.translation.height) }.onEnded { let_go($0.predictedEndTranslation.height) })
    }
    private func title(_ p: Page) -> String { p == .who ? game.being?.name ?? Pages.words.one("nobody") : Pages.words.one("nav." + p.rawValue) }
}

private struct Title: View {
    let says: String
    var body: some View { Text(says).font(.title(60)).lineLimit(2).minimumScaleFactor(0.5).padding(.leading, -3).padding(.bottom, 8).accessibilityAddTraits(.isHeader) }
}
private struct Heading: View {
    let says: String
    var body: some View { Text(says).font(.name(20)).padding(.top, 24).padding(.bottom, 12).accessibilityAddTraits(.isHeader) }
}
private extension Text {
    /// A sentence, and something said more quietly.
    func say() -> some View { font(.line(21)).lineSpacing(3) }
    func quiet(_ d: Dig, _ size: CGFloat = 17) -> some View { font(.line(size)).lineSpacing(3).foregroundStyle(Color(d.soil.faint)) }
}

// Who it is.

private struct WhoItIs: View {
    let d: Dig
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let b = d.game.being {
                let t = d.text, close = t.close(b), can = t.can(b), grew = t.grew(b, now: d.game.seen.now), is_ = Words.all.become(b)
                Layer(color: Color(d.soil.layer(0)), seed: nil, wide: d.wide) {
                    Title(says: d.name); Text(t.age(b, now: d.game.seen.now)).quiet(d).frame(maxWidth: 320, alignment: .leading).padding(.bottom, 22)
                    VStack(alignment: .leading, spacing: 12) { ForEach(is_, id: \.self) { Text($0).say() } }
                }
                if !close.isEmpty { den(close) }
                if !can.isEmpty { Layer(color: Color(d.soil.layer(2)), seed: 6, wide: d.wide) { Heading(says: t.one("who.can")); VStack(alignment: .leading, spacing: 12) { ForEach(can, id: \.self) { Text($0).say() } } } }
                Layer(color: Color(d.soil.layer(4)), seed: 11, wide: d.wide) {
                    let have = grew.suffix(4)
                    if have.count > 1 {
                        Heading(says: t.one("who.grew"))
                        HStack(alignment: .bottom, spacing: 0) {
                            ForEach(Array(have.enumerated()), id: \.offset) { i, g in
                                let r = 36 + CGFloat(i) * 1.5
                                VStack(spacing: 4) { Nest(rx: r, ry: r, seed: 20 + i, soil: d.soil) { Drawn(game: d.game, shot: .look(g.0, of: b), fits: true) }; Text(g.1).font(.line(15)).foregroundStyle(Color(d.soil.faint)).multilineTextAlignment(.center) }.frame(maxWidth: .infinity).accessibilityElement(children: .combine)
                            }
                        }.padding(.horizontal, -10)
                    }
                    Button { d.game.rename() } label: { Text(t.one("who.rename")).font(.word(18)).frame(minHeight: 44) }.buttonStyle(.plain).padding(.top, 22)
                }
            }
        }
    }
    /// A burrow with a chamber for each thing it keeps close.
    private func den(_ close: [(Being.Close, String)]) -> some View {
        Layer(color: Color(d.soil.layer(1)), seed: 3, wide: d.wide) {
            Heading(says: d.text.one("who.close"))
            VStack(spacing: 0) {
                ForEach(Array(close.enumerated()), id: \.offset) { i, c in
                    let left = i % 2 == 0, hole = Nest(rx: 86, ry: 78, seed: i * 3 + 1, soil: d.soil, sits: false) { Drawn(game: d.game, shot: .close(c.0, hour: d.game.hour)) }, says = Text(c.1).font(.line(18)).lineSpacing(3).multilineTextAlignment(left ? .leading : .trailing).frame(maxWidth: .infinity, alignment: left ? .leading : .trailing)
                    HStack(spacing: 12) { if left { hole; says } else { says; hole } }.frame(minHeight: 178).padding(.leading, left ? -6 : 0).padding(.trailing, left ? 0 : -6).accessibilityElement(children: .ignore).accessibilityLabel(c.1)
                }
            }
            .background(alignment: .topLeading) { Tunnel(points: tunnel(close.count), soil: d.soil).frame(width: 393, height: 10, alignment: .topLeading).offset(x: d.middle(0) - 26) }
        }
    }
    private func tunnel(_ n: Int) -> [Outline.P] { let x = [110.0, 282, 112]; return (0..<n).map { [x[$0], 90 + Double($0) * 180] } + (n == 3 ? [[112, 545]] : []) }
}

// Its days: today is on top, the first day at the bottom, and under it lies its eggshell.

private struct ItsDays: View {
    let d: Dig
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            let t = d.text, all = d.game.being.map { t.days($0, now: d.game.seen.now) } ?? []
            Layer(color: Color(d.soil.layer(0)), seed: nil, wide: d.wide) { Title(says: t.one("days.title")) }
            LazyVStack(spacing: 0) {
                ForEach(Array(all.enumerated()), id: \.offset) { i, e in
                    let w = ([322, 300, 330, 286, 304, 292, 318] as [CGFloat])[i % 7], left = i % 2 == 0
                    Layer(color: Color(d.soil.layer(i + 1)), seed: i * 3 + 2, wide: d.wide) {
                        Paper(game: d.game, shot: .day(e.0, of: d.game.being!, hour: d.game.light(at: e.0.at)), wide: w, high: (w * 0.68).rounded(), seed: i + 3, soil: d.soil, says: e.says).frame(maxWidth: .infinity, alignment: left ? .leading : .trailing).padding(.leading, left ? -6 : 0).padding(.top, 16)
                        Text(e.when).font(.name(18)).padding(.top, 12).padding(.bottom, 3); Text(e.says).say()
                    }
                    .overlay(alignment: i % 3 == 1 ? .topLeading : .topTrailing) { if i % 3 == 1 { Stone(wide: 34, high: 20, seed: i, soil: d.soil).offset(x: 12, y: 40) } else if i % 3 == 2 { Stone(wide: 44, high: 26, seed: i + 2, soil: d.soil).offset(x: 20, y: 120) } }
                    .accessibilityElement(children: .combine)
                }
            }
            if d.game.being?.hatched != nil {
                Layer(color: Color(d.soil.deep), seed: 40, wide: d.wide) { Shell(colors: d.game.colors).padding(.top, 46).padding(.bottom, 14); Text(t.one("days.end")).quiet(d).frame(maxWidth: 320, alignment: .leading).padding(.bottom, 40) }
            }
        }
    }
}
/// Two bits of the egg it came out of, in its colors.
private struct Shell: View {
    let colors: [(lit: Tint, dim: Tint)]
    var body: some View {
        Canvas { g, _ in
            func bit(_ p: [[CGFloat]], _ t: Tint) { var q = Path(); q.move(to: CGPoint(x: p[0][0], y: p[0][1])); for s in p.dropFirst() { if s.count == 2 { q.addLine(to: CGPoint(x: s[0], y: s[1])) } else { q.addCurve(to: CGPoint(x: s[4], y: s[5]), control1: CGPoint(x: s[0], y: s[1]), control2: CGPoint(x: s[2], y: s[3])) } }; q.closeSubpath(); g.fill(q, with: .color(Color(t))) }
            guard let a = colors.first, let b = colors.last else { return }
            bit([[14, 50], [16, 22, 42, 8, 62, 12], [56, 24], [68, 30], [58, 40], [70, 52], [50, 62, 24, 62, 14, 50]], a.lit); bit([[14, 50], [24, 62, 50, 62, 70, 52], [62, 45], [46, 53, 28, 54, 14, 50]], a.dim)
            bit([[92, 54], [90, 38, 104, 26, 122, 30], [116, 38], [128, 44], [124, 56], [112, 62, 98, 62, 92, 54]], b.lit); bit([[92, 54], [98, 62, 112, 62, 124, 56], [122, 51], [112, 56, 100, 57, 92, 54]], b.dim)
        }.frame(width: 150, height: 64).accessibilityHidden(true)
    }
}

// The family: roots. The youngest is nearest to the light.

private struct TheFamily: View {
    let d: Dig
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            let t = d.text, family = d.game.seen.family, r = Roots(family)
            Layer(color: .clear, seed: nil, wide: d.wide) { Title(says: t.one("family.title")); if family.count > 1 { Text(t.one("family.line")).quiet(d) } }.zIndex(1)
            if family.count < 2 {
                Layer(color: Color(d.soil.layer(0)), seed: nil, wide: d.wide) {
                    if let b = d.game.being, b.hatched != nil { Nest(rx: 92, ry: 84, seed: 31, soil: d.soil) { Drawn(game: d.game, shot: .body(b.id, now: d.game.seen.now), fits: true) }.frame(maxWidth: .infinity).padding(.vertical, 14).accessibilityHidden(true) }
                    VStack(alignment: .leading, spacing: 12) { ForEach(t["family.alone"], id: \.self) { Text($0.replacingOccurrences(of: "{name}", with: d.name)).say() } }
                }
            } else {
                ZStack(alignment: .topLeading) {
                    ForEach(Array(r.roots.enumerated()), id: \.offset) { _, q in
                        let p = r.seats[q.parent], c = r.seats[q.child]; Cutout(Earth.root([c.x, c.y + 40], [p.x + (c.x < p.x ? -14 : 14), p.y - 50], from: 22, to: 15)).fill(Color(d.soil.tunnel))
                    }
                    if let y = r.seats.first { Cutout(Earth.root([150, -150], [y.x, y.y - 50], from: 10, to: 30)).fill(Color(d.soil.tunnel)) }
                    ForEach(Array(r.seats.enumerated()), id: \.element.kin.id) { i, s in seat(s, i) }
                }.frame(width: 393, height: r.high, alignment: .topLeading).offset(x: d.middle(0)).frame(maxWidth: .infinity, alignment: .leading)
                Layer(color: Color(d.soil.layer(0)), seed: nil, wide: d.wide) { if let f = oldest(family), let n = f.name { Text(Beginning.of(f.country ?? d.game.country).before.replacingOccurrences(of: "{name}", with: n)).quiet(d, 16).frame(maxWidth: 260, alignment: .leading).padding(.leading, 60) } }
                if family.contains(where: \.died) { Layer(color: Color(d.soil.layer(4)), seed: 14, wide: d.wide) { Text(t.one("family.asleep")).quiet(d).padding(.top, 18) } }
            }
            CallAFriend(d: d)
        }
    }
    /// The first one here, if nobody knows who came before.
    private func oldest(_ f: [Kin]) -> Kin? { f.filter { $0.parents.isEmpty && $0.with == nil }.min { $0.born < $1.born } }
    private func says(_ k: Kin) -> String {
        let t = d.text; if let s = k.says { return s }
        if let w = k.with { return t.one(k.died ? "family.lived" : "family.with", w) }
        return k.id == oldest(d.game.seen.family)?.id ? t.one("family.first") : ""
    }
    @ViewBuilder private func seat(_ s: Roots.Seat, _ i: Int) -> some View {
        let ry = s.wide * 0.93, w = s.wide * 2 + 16, h = ry * 2 + 16, left = s.x < 200
        let says = VStack(alignment: s.alone && !left ? .trailing : .leading, spacing: 1) { Text(s.kin.name ?? d.text.one("nobody")).font(.name(20)); Text(says(s.kin)).font(.line(15.5)).lineSpacing(2).foregroundStyle(Color(d.soil.faint)) }.multilineTextAlignment(s.alone && !left ? .trailing : .leading)
        Nest(rx: s.wide, ry: ry, seed: 31 + i, soil: d.soil) { Drawn(game: d.game, shot: .body(s.kin.id, died: s.kin.died, now: d.game.seen.now), fits: true) }.offset(x: s.x - w / 2, y: s.y - h / 2).accessibilityHidden(true)
        if s.alone { says.frame(width: 150, alignment: left ? .leading : .trailing).offset(x: left ? s.x + w / 2 + 4 : s.x - w / 2 - 154, y: s.y - 34) } else { says.frame(width: 170, alignment: .leading).offset(x: s.x - w / 2 + 8, y: s.y + h / 2 + 2) }
    }
}

// Elsewhere: a tunnel with holes. One looks through each into the country.

private struct ElsewherePage: View {
    let d: Dig, close: () -> Void
    private let step: CGFloat = 158
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            let t = d.text, all = Elsewhere.all.sorted { a, _ in a.id == d.game.country }
            Layer(color: .clear, seed: nil, wide: d.wide) { Title(says: t.one("elsewhere.title")); Text(t.one("elsewhere.line")).quiet(d) }.zIndex(1)
            ZStack(alignment: .topLeading) {
                ForEach(Array([3, 6, 8].enumerated()), id: \.offset) { i, n in
                    let y = CGFloat(n) * step - 70, c = Color(d.soil.layer([2, 4, 6][i]))
                    c.frame(height: CGFloat(all.count) * step + 20 - y).overlay(alignment: .top) { Cutout(Earth.layer(wide: d.wide, high: 26, deep: 31, seed: i * 5 + 3)).fill(c).frame(height: 30).offset(y: -29) }.offset(y: y).accessibilityHidden(true)
                }
                Tunnel(points: [[196, -98]] + all.indices.map { [$0 % 2 == 0 ? 108 : 284, 84 + Double($0) * step] }, soil: d.soil, wide: 44).offset(x: d.middle(0))
                VStack(spacing: 0) { ForEach(Array(all.enumerated()), id: \.element.id) { i, e in hole(e, i).frame(height: step) } }.padding(.top, 6).frame(width: 393).offset(x: d.middle(0))
            }.frame(height: CGFloat(all.count) * step + 20, alignment: .top)
        }
    }
    @ViewBuilder private func hole(_ e: Elsewhere, _ i: Int) -> some View {
        let here = e.id == d.game.country, left = i % 2 == 0, lives = living(e.id), open = !here && e.isThere && lives != nil && !d.game.visit.isOn // nobody leaves while a guest is there
        let pic = Nest(rx: 74, ry: 68, seed: 50 + i, soil: d.soil, sits: false) { if here { Drawn(game: d.game, shot: .place(hour: d.game.hour)) } else if e.isThere { Drawn(game: d.game, shot: .country(e.id)) } else { Strip(country: e, seed: UInt32(i + 1)) } }
        let says = VStack(alignment: left ? .leading : .trailing, spacing: 2) {
            Text(e.name).font(.name(21)); Text(here ? d.text.one("elsewhere.here") : e.line).font(.line(16)).lineSpacing(2).foregroundStyle(Color(d.soil.faint)); if let lives { Text(lives).font(.line(16)) }; if open { Text(d.text.one("elsewhere.go")).font(.word(18)).padding(.top, 2) }
        }.multilineTextAlignment(left ? .leading : .trailing).minimumScaleFactor(0.6).frame(maxWidth: .infinity, alignment: left ? .leading : .trailing)
        HStack(spacing: 10) { if left { pic; says } else { says; pic } }.padding(.leading, left ? 26 : 20).padding(.trailing, left ? 20 : 26).contentShape(Rectangle()).onTapGesture { if here { close() } else if open { go(e.id) } }.accessibilityElement(children: .combine).accessibilityAddTraits(here || open ? .isButton : [])
    }
    private func go(_ id: String) { d.game.go(to: id); close() }
    private func living(_ id: String) -> String? {
        let n = d.game.seen.family.filter { $0.country == id && !$0.died }.compactMap(\.name); guard let last = n.last else { return nil }
        return n.count == 1 ? d.text.one("elsewhere.lives", last) : d.text.one("elsewhere.live", n.dropLast().joined(separator: ", ") + " and " + last)
    }
}
/// A country that the app can't draw yet: its sky and three lines of its land, in its own colors.
private struct Strip: View {
    let country: Elsewhere, seed: UInt32
    var body: some View {
        Canvas { g, size in
            func color(_ n: String) -> GraphicsContext.Shading { .color(Color(hex: country.colors[n] ?? "#888888")) }
            var c = Chance(seed &* 977); _ = c.next(); let w = size.width, h = size.height
            g.fill(Path(CGRect(origin: .zero, size: size)), with: color("sky")); g.fill(Path(CGRect(x: 0, y: h * 0.44, width: w, height: h)), with: color("low"))
            let r = h * c.next(0.07, 0.11), x = w * c.next(0.3, 0.7), y = h * c.next(0.24, 0.36); g.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: color("disc"))
            for (n, name) in ["far", "ground2", "ground"].enumerated() {
                let low = h * (0.52 + 0.14 * CGFloat(n)), high = h * (0.14 - 0.02 * CGFloat(n)), a = c.next(0, 6), f = c.next(1, 2), kind = Int(seed) % 3; var p = Path(); p.move(to: CGPoint(x: 0, y: h))
                for i in 0...120 { let u = CGFloat(i) / 120, s = sin(Double(u) * 6.283 * f / 2 + a), v = kind == 0 ? s : kind == 1 ? abs(s) * 2 - 1 : max(-1, min(0.5, s * 1.9)); p.addLine(to: CGPoint(x: u * w, y: low - high * CGFloat(v) * 0.5)) }
                p.addLine(to: CGPoint(x: w, y: h)); p.closeSubpath(); g.fill(p, with: color(name))
            }
        }
    }
}

// As you like it: sentences, and a pebble beside each. Bright is yes, dark is no.

private struct AsYouLikeIt: View {
    let d: Dig
    @Bindable var game: Game
    @State private var letters = false
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            let t = d.text
            Layer(color: Color(d.soil.layer(0)), seed: nil, wide: d.wide) {
                Title(says: t.one("settings.title")).padding(.bottom, 20)
                if game.unsaved { Text(t.one("settings.unsaved")).say().padding(.bottom, 16) }
                say("sound", 3, $game.choices.sound); say("touch", 4, $game.choices.touch); say("mayCall", 5, $game.choices.mayCall)
                if game.muted, game.choices.mayCall { Button { if let u = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(u) } } label: { Text(t.one("settings.mayCall.not")).quiet(d, 16).multilineTextAlignment(.leading).frame(maxWidth: 270, minHeight: 44, alignment: .leading) }.buttonStyle(.plain) }
                say("wordsStay", 6, $game.choices.wordsStay); say("allWords", 7, $game.choices.allWords); say("calm", 8, $game.choices.calm); say("clear", 9, $game.choices.clear)
            }
            Layer(color: Color(d.soil.layer(2)), seed: 8, wide: d.wide) {
                VStack(alignment: .leading, spacing: 10) { ForEach(t["settings.foot"], id: \.self) { Text($0).quiet(d) } }.padding(.top, 26)
                Button { letters.toggle() } label: { Text(t.one("settings.letters")).quiet(d).multilineTextAlignment(.leading).frame(minHeight: 44, alignment: .leading) }.buttonStyle(.plain).padding(.top, 6)
                if letters { Text(Self.license).font(.footnote).foregroundStyle(Color(d.soil.faint)).padding(.top, 8) }
            }
        }
    }
    private func say(_ key: String, _ seed: Int, _ on: Binding<Bool>) -> some View {
        let l = d.text["settings." + key], yes = on.wrappedValue, s = Earth.stone(33, 21, 54, 32, seed: seed)
        return Button { withAnimation(.spring(response: 0.28, dampingFraction: 0.6)) { on.wrappedValue.toggle() } } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) { Text(l.first ?? "").font(.word(21)); Text(l.last ?? "").font(.line(16)).lineSpacing(2).foregroundStyle(Color(d.soil.faint)) }.multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                ZStack {
                    ZStack(alignment: .topLeading) { Cutout(s.all).fill(yes ? Color(hex: "#fff1d6") : Color(d.soil.hollow)); Cutout(s.low).fill(yes ? Color(hex: "#e2a88e") : Color(d.soil.shade)) }.scaleEffect(x: 1, y: yes ? 1 : 0.94)
                    Text(d.text.one(yes ? "settings.yes" : "settings.no")).font(yes ? .name(18) : .word(18)).foregroundStyle(yes ? Color(hex: "#3a2030") : Color(d.soil.faint)).fixedSize()
                }.frame(width: 66, height: 42)
            }.padding(.vertical, 11).frame(minHeight: 64).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityElement(children: .ignore).accessibilityLabel(l.first ?? "").accessibilityHint(l.last ?? "").accessibilityValue(d.text.one(yes ? "settings.yes" : "settings.no")).accessibilityAddTraits(.isToggle)
    }
    private static let license = Bundle.main.url(forResource: "OFL", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
}
