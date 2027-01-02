// The little of a visit that isn't in the land: where one calls for a friend, the words that come and go with the guest, and what makes signs and nest
// something that a finger, and VoiceOver, can touch.
import MorrowCore
import MorrowFriends
import SwiftUI
import UIKit

/// On the page of the family, right under its title: below everybody nobody would find it.
struct CallAFriend: View {
    let d: Dig
    var body: some View {
        if d.game.mayCall, let b = d.game.being, d.game.visit.canCall(b) { // both have to be there
            let t = VisitWords.standard
            VStack(alignment: .leading, spacing: 14) {
                Text(t.one("family")).font(.line(21)).lineSpacing(3).accessibilityLabel(t.aloud("family"))
                GroundButton(says: t.one("word.call"), aloud: t.aloud("word.call"), wide: 190, game: d.game) { withAnimation(.spring(response: 0.42, dampingFraction: 0.95)) { d.game.page = nil }; if d.game.mayCall { d.game.visit.call(b) } }
            }.padding(.bottom, 20)
        }
    }
}

/// The words of a visit, in the same row as those of the day.
struct VisitWordsToTouch: View {
    let visit: Visiting, game: Game, night: Bool, wide: CGFloat
    @Environment(\.openURL) private var open
    var body: some View {
        ForEach(visit.words, id: \.self) { w in
            Card(says: w.says, night: night, wide: wide, game: game) { if w == .settings { if let u = URL(string: UIApplication.openSettingsURLString) { open(u) } } else { visit.say(w) } }
                .accessibilityLabel(w.aloud).transition(.opacity)
        }
    }
}

/// Over the land, and not to be seen: the three signs of each phone, and the nest. Never smaller than a thumb.
struct VisitTargets: View {
    let visit: Visiting, size: CGSize, high: CGFloat, above: CGFloat, feels: Bool
    var body: some View {
        ZStack {
            ForEach(visit.targets, id: \.key) { t in
                Button { visit.touch(t.what) } label: { Color.clear.contentShape(Rectangle()) }.buttonStyle(Pressed { visit.pressed(t.what) })
                    .frame(width: max(72, t.wide * size.width), height: max(64, t.high * high)).position(x: t.x * size.width, y: t.y * high - above).accessibilityLabel(visit.aloud(t.what))
            }
        }.sensoryFeedback(trigger: visit.touched) { _, _ in feels ? .impact(weight: .light) : nil }
    }
}
/// Nothing to be seen of it here: the thing below it answers, as soon as the finger is down.
private struct Pressed: ButtonStyle {
    let down: () -> Void
    func makeBody(configuration c: Configuration) -> some View { c.label.onChange(of: c.isPressed) { _, now in if now { down() } } }
}
extension VisitStage.Target { var key: Int { switch what { case .signs(let id): id; case .nest: -1 } } }
