// What is under the grass, as views: the edge, layers, hollows, tunnels, stones and pictures cut from paper. The shapes and colors come from the core
// (Earth, Soil). Everything is measured for a picture 393 wide and stands in the middle of a wider one.
import MorrowCore
import SwiftUI

extension Color { nonisolated init(_ t: Tint) { self.init(red: Double(t.r) / 255, green: Double(t.g) / 255, blue: Double(t.b) / 255) } }

/// A shape of the core.
struct Cutout: Shape {
    let outline: Outline
    init(_ o: Outline) { outline = o }
    nonisolated func path(in r: CGRect) -> Path {
        func at(_ p: Outline.P) -> CGPoint { CGPoint(x: r.minX + p.x, y: r.minY + p.y) }
        var q = Path()
        for s in outline.steps {
            switch s {
            case .move(let p): q.move(to: at(p))
            case .line(let p): q.addLine(to: at(p))
            case .quad(let p, let a): q.addQuadCurve(to: at(p), control: at(a))
            case .curve(let p, let a, let b): q.addCurve(to: at(p), control1: at(a), control2: at(b))
            case .close: q.closeSubpath()
            }
        }
        return q
    }
}

/// The upper edge of the ground, as the country cuts it: 76 high, in three cuts.
struct EdgeOfGround: View {
    let kind: Earth.Edge, soil: Soil, wide: CGFloat
    var body: some View {
        ZStack(alignment: .topLeading) {
            Cutout(Earth.edge(kind, wide: wide, high: 46, y: 46, seed: 5, blade: 15)).fill(Color(soil.grass[1]))
            Cutout(Earth.edge(kind, wide: wide, high: 38, y: 60, seed: 9, blade: 13)).fill(Color(soil.grass[1].to(soil.grass[2], 0.62)))
            Cutout(Earth.edge(kind, wide: wide, high: 30, y: 76, seed: 2, blade: 11)).fill(Color(soil.earth))
        }.frame(height: 76, alignment: .top).accessibilityHidden(true)
    }
}

/// One layer of the ground with something in it. The next one begins where somebody has cut.
struct Layer<Content: View>: View {
    let color: Color, seed: Int?, wide: CGFloat
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(.horizontal, 26).padding(.bottom, 34).frame(maxWidth: .infinity, alignment: .leading).background(color)
            .overlay(alignment: .top) { if let seed { Cutout(Earth.layer(wide: wide, high: 26, deep: 31, seed: seed)).fill(color).frame(height: 30).offset(y: -29).accessibilityHidden(true) } }
    }
}

struct Stone: View {
    let wide, high: CGFloat, seed: Int, soil: Soil
    var body: some View {
        let s = Earth.stone(wide / 2 + 4, high / 2 + 4, wide, high, seed: seed)
        ZStack(alignment: .topLeading) { Cutout(s.all).fill(Color(soil.hollow)); Cutout(s.low).fill(Color(soil.shade)) }.frame(width: wide + 8, height: high + 8).accessibilityHidden(true)
    }
}

/// A picture that the app draws: it is asked for when it is first seen.
struct Drawn: View {
    let game: Game, shot: Game.Shot
    var fits = false
    var body: some View {
        ZStack { if let i = game.pictures[shot.key] { if fits { Image(uiImage: i).resizable().scaledToFit() } else { Image(uiImage: i).resizable().scaledToFill() } } }
            .animation(.easeOut(duration: 0.4), value: game.pictures[shot.key] != nil).onAppear { game.want(shot) }
    }
}

/// A picture on a piece of paper that somebody has cut, and the paper's own shadow, flat.
struct Paper: View {
    let game: Game, shot: Game.Shot, wide, high: CGFloat, seed: Int, soil: Soil, says: String
    var body: some View {
        let cut = Cutout(Earth.cut(wide, high, seed: seed))
        ZStack(alignment: .topLeading) {
            cut.fill(Color(soil.shade)).offset(x: 6, y: 8)
            ZStack { Color(soil.grass[2]); Drawn(game: game, shot: shot) }.frame(width: wide, height: high).clipShape(cut)
        }.frame(width: wide + 8, height: high + 9, alignment: .topLeading).accessibilityElement().accessibilityLabel(says).accessibilityAddTraits(.isImage)
    }
}

/// A hollow in the ground with something in it; the edge throws a shade from above. sits: it stands on its floor, and else the hollow is a window.
struct Nest<Content: View>: View {
    let rx, ry: CGFloat, seed: Int, soil: Soil
    var sits = true
    @ViewBuilder let content: Content
    var body: some View {
        let w = rx * 2 + 16, h = ry * 2 + 16, hole = Cutout(Earth.hollow(w / 2, h / 2, rx, ry, seed: seed))
        ZStack {
            hole.fill(Color(soil.shade)).offset(y: -4)
            ZStack(alignment: .bottom) {
                Color(soil.hollow)
                if sits { Ellipse().fill(Color(soil.shade)).frame(width: rx * 1.32, height: ry * 0.3).offset(x: 5, y: -9 - ry * 0.05); content.frame(width: rx * 1.62, height: ry * 1.5).offset(y: -8 - ry * 0.16) } else { content.frame(width: w, height: h) }
                Rim(w: w, h: h, rx: rx, ry: ry, seed: seed).fill(Color(soil.shade).opacity(sits ? 1 : 0.5), style: FillStyle(eoFill: true))
            }.frame(width: w, height: h).clipShape(hole)
        }.frame(width: w, height: h)
    }
}
/// The hollow without the same a little lower: what the light from above doesn't reach.
private struct Rim: Shape {
    let w, h, rx, ry: CGFloat, seed: Int
    nonisolated func path(in r: CGRect) -> Path {
        var p = Cutout(Earth.hollow(w / 2, h / 2, rx, ry, seed: seed)).path(in: r); p.addPath(Cutout(Earth.hollow(w / 2, h / 2 + 9, rx, ry, seed: seed)).path(in: r)); return p
    }
}

/// A way under the ground: broad and dark, and on it a little lower one that is lighter.
struct Tunnel: View {
    let points: [Outline.P], soil: Soil
    var wide: CGFloat = 46
    var body: some View {
        ZStack(alignment: .topLeading) {
            Cutout(Earth.way(points)).stroke(Color(soil.shade), style: StrokeStyle(lineWidth: wide, lineCap: .round))
            Cutout(Earth.way(points.map { [$0.x, $0.y + 3] })).stroke(Color(soil.tunnel), style: StrokeStyle(lineWidth: wide - 10, lineCap: .round))
        }.accessibilityHidden(true)
    }
}

/// The row of words under every page, cut off above like everything else.
struct RowEdge: Shape {
    nonisolated func path(in r: CGRect) -> Path {
        var p = Path(); p.move(to: CGPoint(x: r.minX, y: r.minY + 9)); for (x, y) in [(0.12, 3), (0.31, 8), (0.52, 1), (0.7, 7), (0.88, 2), (1, 8)] as [(CGFloat, CGFloat)] { p.addLine(to: CGPoint(x: r.minX + r.width * x, y: r.minY + y)) }
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); p.closeSubpath(); return p
    }
}
