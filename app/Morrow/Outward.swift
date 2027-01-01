// What the app leaves behind when somebody goes: the next days for the widget, with a picture for each thing that happens in them, and a notification for what
// can't wait. Pictures have to be drawn before the phone has put the app away: from then on nobody may use the graphics chip.
import MorrowCore
import SwiftUI
import UIKit
@preconcurrency import UserNotifications
import WidgetKit

@MainActor enum Outward {
    /// As the widget shows somebody: from near, and higher in the picture, since there is ground before its lower edge. Three pixels for each point.
    static func draw(_ g: Glimpse, _ size: (name: String, wide: Int, high: Int), of scene: Encounter, _ renderer: Renderer) throws -> UIImage {
        let place = g.what == .asleep ? "PlaceKind_Den" : "PlaceKind_Clearing", pose = Outside.pose(g.what), (p, parts) = scene.portrait(pose.action, place: place, hour: g.hour, aspect: Double(size.wide) / Double(size.high), alone: g.what == .nobody, signs: pose.signs, low: Outside.ground(size.name, bad: g.bad) / Double(size.high))
        return UIImage(cgImage: try renderer.image(p, try Bodies().things(parts, renderer.creatures), width: size.wide * 3, height: size.high * 3))
    }
    /// Puts everything down, and calls up the widget. What there is already isn't drawn again. Without a picture a widget still has its sentence.
    static func leave(_ o: Outside, of scene: Encounter, _ renderer: Renderer) {
        guard let folder = Outdoors.folder, let all = try? JSONEncoder().encode(o) else { return }; let files = FileManager.default; try? files.createDirectory(at: folder, withIntermediateDirectories: true); var kept = Set([Outside.file])
        for g in o.glimpses { for s in Outside.sizes {
            let name = Outside.picture(g, s.name), to = folder.appending(path: name); kept.insert(name); if files.fileExists(atPath: to.path) || UIApplication.shared.applicationState == .background { continue }
            do { try draw(g, s, of: scene, renderer).jpegData(compressionQuality: 0.86)?.write(to: to, options: .atomic) } catch { print("no picture for the widget: \(error)") }
        } }
        do { try all.write(to: folder.appending(path: Outside.file), options: .atomic) } catch { print("nothing for the widget: \(error)"); return }
        for f in (try? files.contentsOfDirectory(atPath: folder.path)) ?? [] where !kept.contains(f) { try? files.removeItem(at: folder.appending(path: f)) }
        WidgetCenter.shared.reloadAllTimelines()
    }

    // Notifications. None is ever sent by anybody: the phone says itself what was put down here, if nobody has come until then.

    static func call(_ calls: [Call], now: Second) {
        let center = UNUserNotificationCenter.current(); center.removeAllPendingNotificationRequests()
        for c in calls where c.at > now { let n = UNMutableNotificationContent(); n.title = c.title; n.body = c.text; n.sound = .default; center.add(UNNotificationRequest(identifier: c.about, content: n, trigger: UNTimeIntervalNotificationTrigger(timeInterval: Double(c.at - now), repeats: false))) }
    }
    /// Somebody is here: nobody has to be called any more.
    static func here() { let c = UNUserNotificationCenter.current(); c.removeAllPendingNotificationRequests(); c.removeAllDeliveredNotifications() }
    /// Asked once, when somebody has just got a name. Whether it is allowed.
    static func ask() async -> Bool { (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false }
    static func denied() async -> Bool { await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied }
}

#if targetEnvironment(simulator)
/// The widgets as they come out, side by side, for the pictures of the workflow: `-outside`.
struct Faces: View {
    @State private var all: [(glimpse: Glimpse, size: (name: String, wide: Int, high: Int), image: UIImage)] = []
    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 16) { ForEach(Array(all.prefix(2).enumerated()), id: \.offset) { face($1) } }
            ForEach(Array(all.dropFirst(2).enumerated()), id: \.offset) { face($1) }
        }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(hex: "#b9d6d2")).task { do { try await draw() } catch { print("no widgets: \(error)") } }
    }
    private func face(_ f: (glimpse: Glimpse, size: (name: String, wide: Int, high: Int), image: UIImage)) -> some View {
        WidgetFace(glimpse: f.glimpse, size: f.size.name, image: f.image, wide: CGFloat(f.size.wide), high: CGFloat(f.size.high)).clipShape(RoundedRectangle(cornerRadius: 24))
    }
    private func draw() async throws {
        let now = Second(Date().timeIntervalSince1970), load = await Task.detached { Load("wind") }.value, renderer = try Renderer(); try renderer.go(to: load)
        for (who, size, hour) in [("known", 0, 0.0), ("starving", 0, 0.5), ("gone", 1, 0), ("freezing", 2, 1)] as [(String, Int, Double)] {
            let l = StandIn(now: now, as: who); var s = Encounter(World(load.place, hour: hour), l.seen); s.grow(by: l); guard let g = Outside([l.seen], parted: [], country: "wind", light: { _ in hour }).glimpses.first else { continue }
            all.append((g, Outside.sizes[size], try Outward.draw(g, Outside.sizes[size], of: s, renderer)))
        }
    }
}
#endif
