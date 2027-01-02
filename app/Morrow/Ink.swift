// Type and color of everything that is written. Names and titles in Fraunces italic, and everything else upright, in the phone's own round letters (Shared/Paper.swift); ink in the sky by the hour, and the colors of the earth under the grass.
import SwiftUI

extension Color {
    /// Ink that can be read on that: dark on what is light, and cream on what is dark.
    static func ink(on hex: String) -> Color {
        let v = UInt32(hex.dropFirst(), radix: 16) ?? 0, light = [(16, 0.2126), (8, 0.7152), (0, 0.0722)].reduce(0.0) { $0 + pow(Double((v >> UInt32($1.0)) & 255) / 255, 2.2) * $1.1 }
        return Color(hex: light > 0.24 ? "#0f3740" : "#fff6dc")
    }
}

/// What writing looks like at an hour: 0 day, .5 dusk, 1 night.
struct Ink: Equatable {
    /// In the sky, and the sky's own color round each letter, so that a cloud behind it doesn't matter.
    let sky, halo: Color
    /// At the lower edge, over grass that gets darker there.
    let paper = Color(hex: "#fff6dc")
    /// The earth, the grass right before it, writing on it, and writing that matters less. Both are easy to read on it (at least 7 to 1, and 4.5 to 1).
    let earth, grass, far, faint: Color
    let night: Bool

    init(_ hour: Double) {
        night = hour >= 0.75
        switch hour {
        case ..<0.3: sky = Color(hex: "#123f48"); halo = Color(hex: "#bee2d6"); earth = Color(hex: "#123f48"); grass = Color(hex: "#3f8468"); far = Color(hex: "#a8bb4d"); faint = Color(hex: "#a9cfc2")
        case ..<0.75: sky = Color(hex: "#4a1f33"); halo = Color(hex: "#ffdcb4"); earth = Color(hex: "#3a2140"); grass = Color(hex: "#6a5273"); far = Color(hex: "#c9735a"); faint = Color(hex: "#dcb3ad")
        default: sky = Color(hex: "#ffeebb"); halo = Color(hex: "#10343e"); earth = Color(hex: "#0a2a34"); grass = Color(hex: "#17474f"); far = Color(hex: "#337a70"); faint = Color(hex: "#8fc0b4")
        }
    }
}

/// Words or buttons in a row, in the middle, all on one line below, and in as many rows as they need when letters are large.
struct Wrapping: Layout {
    var across: CGFloat = 4, down: CGFloat = 0
    private func rows(_ width: CGFloat, _ subviews: Subviews) -> [[(Int, CGSize)]] {
        var out: [[(Int, CGSize)]] = [[]], x: CGFloat = 0
        for (i, s) in subviews.enumerated() {
            let size = s.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { out.append([]); x = 0 }
            out[out.count - 1].append((i, size)); x += size.width + across
        }
        return out
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let r = rows(proposal.width ?? 360, subviews)
        return CGSize(width: proposal.width ?? 360, height: r.reduce(0) { $0 + ($1.map(\.1.height).max() ?? 0) } + down * CGFloat(max(0, r.count - 1)))
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = b.minY
        for row in rows(b.width, subviews) {
            let wide = row.reduce(0) { $0 + $1.1.width } + across * CGFloat(max(0, row.count - 1)), high = row.map(\.1.height).max() ?? 0; var x = b.midX - wide / 2
            for (i, s) in row { subviews[i].place(at: CGPoint(x: x, y: y + high - s.height), proposal: ProposedViewSize(s)); x += s.width + across }
            y += high + down
        }
    }
}

/// A word to touch: no frame, no icon, and as large to a finger as it has to be.
struct WordStyle: ButtonStyle {
    var wide: CGFloat = 78, beside: CGFloat = 10
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.padding(.horizontal, beside).frame(minWidth: wide, minHeight: 50).contentShape(Rectangle()).offset(y: configuration.isPressed ? 1.5 : 0).opacity(configuration.isPressed ? 0.75 : 1)
    }
}
