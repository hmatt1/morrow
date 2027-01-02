// How a widget looks: a picture that the app has drawn ahead, and under it the ground with its name in it, cut like everywhere else. When something is
// wrong the ground comes up higher and says so in heavy, upright letters. That can be seen without any color, as a tinted widget has none.
import MorrowCore
import SwiftUI
import UIKit

struct WidgetFace: View {
    let glimpse: Glimpse, size: String, image: UIImage?, wide, high: CGFloat
    var body: some View {
        let up = CGFloat(Outside.ground(size, bad: glimpse.bad)), soil = Soil(glimpse.country, hour: glimpse.hour), large = size == "large", medium = size == "medium", kind = Earth.edge(of: glimpse.country), side: CGFloat = large ? 20 : medium ? 18 : 14
        ZStack(alignment: .bottom) {
            Color(soil.hollow)
            if let image { Image(uiImage: image).resizable().scaledToFill().frame(width: wide, height: high) }
            ZStack(alignment: .top) {
                Cutout(Earth.edge(kind, wide: wide, high: large ? 30 : 20, y: 32, seed: 5, blade: 10)).fill(Color(soil.grass[1])).frame(height: 40, alignment: .top)
                Cutout(Earth.edge(kind, wide: wide, high: large ? 24 : 16, y: 40, seed: 9, blade: 9)).fill(Color(soil.earth)).frame(height: 40, alignment: .top)
                Color(soil.earth).frame(height: up + 1).padding(.top, 39)
            }.frame(width: wide, height: up + 40, alignment: .top)
            VStack(alignment: .leading, spacing: 3) {
                Text(glimpse.says).font(glimpse.isName ? .name(large ? 30 : medium ? 25 : 21) : .plain(glimpse.bad ? (large ? 28 : medium ? 22 : 17) : (large ? 22 : medium ? 20 : 17), .heavy)).lineLimit(large ? 2 : medium && glimpse.bad ? 1 : 2).minimumScaleFactor(0.6)
                if let h = glimpse.help, size != "small" { Text(h).font(.line(large ? 20 : 16)).lineLimit(1).minimumScaleFactor(0.7) }
            }.foregroundStyle(Color(soil.paper)).padding(.horizontal, side).padding(.bottom, 5).frame(width: wide, height: up, alignment: .leading)
        }
        .frame(width: wide, height: high).clipped().dynamicTypeSize(...DynamicTypeSize.xLarge) // a widget has no more room than it has
        .accessibilityElement(children: .ignore).accessibilityLabel(glimpse.aloud ?? glimpse.says + (glimpse.help.map { ". " + $0 } ?? ""))
    }
}
