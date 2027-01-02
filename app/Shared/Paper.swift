// What the app and its widget have in common: letters, colors, and shapes cut from paper.
import MorrowCore
import SwiftUI

extension Font {
    /// All of them grow with the text size that somebody has chosen.
    static func name(_ size: CGFloat = 23) -> Font { .custom("BeastsName", size: size, relativeTo: .title3) }
    /// Everything that isn't a name or a title: the phone's own round letters, upright. Of its sizes the nearest, so that they grow with the text, also where
    /// only so much of that is let through, and get heavier with "Bold Text".
    static func plain(_ size: CGFloat = 20, _ w: Font.Weight = .bold) -> Font {
        let s: Font.TextStyle = switch size { case ..<14: .footnote; case ..<15.5: .subheadline; case ..<16.5: .callout; case ..<18.5: .body; case ..<21: .title3; case ..<25: .title2; case ..<31: .title; default: .largeTitle }
        return .system(s, design: .rounded, weight: w)
    }
    static func line(_ size: CGFloat = 23) -> Font { plain(size * 0.94, .medium) }
    static func word(_ size: CGFloat = 21) -> Font { plain(size * 0.94, .heavy) }
    static func title(_ size: CGFloat = 52) -> Font { .custom("BeastsTitle", size: size, relativeTo: .largeTitle) }
}

extension Color {
    nonisolated init(_ t: Tint) { self.init(red: Double(t.r) / 255, green: Double(t.g) / 255, blue: Double(t.b) / 255) }
    nonisolated init(hex: String) { self.init(Tint(hex)) }
}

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
