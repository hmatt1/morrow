// The little of a visit that isn't in the land: where one calls for a friend, the words that come and go with the guest, and what makes signs and nest
// something that a finger, and VoiceOver, can touch.
import MorrowCore
import MorrowFriends
import SwiftUI
import UIKit

/// On the page of the family, under everybody: a friend's beast could be next.
struct CallAFriend: View {
    let d: Dig
    var body: some View {
        if let b = d.game.being, d.game.visit.canCall(b) {
            let t = VisitWords.standard
            Layer(color: Color(d.soil.layer(3)), seed: 17, wide: d.wide) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(t.one("family")).font(.line(21)).lineSpacing(3)
                    Text(t.aloud("family")).font(.line(17)).lineSpacing(3).foregroundStyle(Color(d.soil.faint))
                }.padding(.top, 20)
                Button { withAnimation(.spring(response: 0.42, dampingFraction: 0.95)) { d.game.page = nil }; d.game.visit.call(b) } label: { Text(t.one("word.call")).font(.word(23)).frame(minHeight: 50) }
                    .buttonStyle(.plain).padding(.top, 8).accessibilityLabel(t.aloud("word.call"))
            }
        }
    }
}

/// The words of a visit, in the same row as those of the day.
struct VisitWordsToTouch: View {
    let visit: Visiting
    @Environment(\.openURL) private var open
    var body: some View {
        ForEach(visit.words, id: \.self) { w in
            Button { if w == .settings { if let u = URL(string: UIApplication.openSettingsURLString) { open(u) } } else { visit.say(w) } } label: { Text(w.says).font(.word()).fixedSize() }
                .buttonStyle(WordStyle()).accessibilityLabel(w.aloud).transition(.opacity)
        }
    }
}

/// Over the land, and not to be seen: the three signs of each phone, and the nest. Never smaller than a thumb.
struct VisitTargets: View {
    let visit: Visiting, size: CGSize, high: CGFloat, above: CGFloat, feels: Bool
    var body: some View {
        ZStack {
            ForEach(visit.targets, id: \.key) { t in
                Button { visit.touch(t.what) } label: { Color.clear.contentShape(Rectangle()) }.buttonStyle(.plain)
                    .frame(width: max(72, t.wide * size.width), height: max(64, t.high * high)).position(x: t.x * size.width, y: t.y * high - above).accessibilityLabel(visit.aloud(t.what))
            }
        }.sensoryFeedback(trigger: visit.touched) { _, _ in feels ? .impact(weight: .light) : nil }
    }
}
extension VisitStage.Target { var key: Int { switch what { case .signs(let id): id; case .nest: -1 } } }
