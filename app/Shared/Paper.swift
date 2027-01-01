// What the app and its widget have in common: letters, colors, and shapes cut from paper.
import MorrowCore
import SwiftUI

extension Font {
    /// All of them grow with the text size that somebody has chosen.
    static func name(_ size: CGFloat = 23) -> Font { .custom("BeastsName", size: size, relativeTo: .title3) }
    static func line(_ size: CGFloat = 23) -> Font { .custom("BeastsLine", size: size, relativeTo: .title3) }
    static func word(_ size: CGFloat = 21) -> Font { .custom("BeastsWord", size: size, relativeTo: .title3) }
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
