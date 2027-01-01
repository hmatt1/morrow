// The widget. It asks nobody anything: the app has put down how the next days go, and it shows that hour by hour.
import MorrowCore
import SwiftUI
import UIKit
import WidgetKit

struct Entry: TimelineEntry { let date: Date, glimpse: Glimpse? }

struct Ahead: TimelineProvider {
    /// Before there has ever been anything: a country in which nobody is to be seen.
    func placeholder(in context: Context) -> Entry { Entry(date: .now, glimpse: nil) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(Entry(date: .now, glimpse: Outdoors.read()?.now(Second(Date.now.timeIntervalSince1970)))) }
    /// Nothing is asked again when it is over. The app says so when there is something new.
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let now = Second(Date.now.timeIntervalSince1970), all = Outdoors.read()
        let entries = [Entry(date: .now, glimpse: all?.now(now))] + (all?.glimpses ?? []).filter { $0.at > now }.map { Entry(date: Date(timeIntervalSince1970: Double($0.at)), glimpse: $0) }
        completion(Timeline(entries: entries, policy: .never))
    }
}

struct Outdoor: View {
    let entry: Entry
    @Environment(\.widgetFamily) private var family
    private var size: String { family == .systemSmall ? "small" : family == .systemMedium ? "medium" : "large" }
    var body: some View {
        GeometryReader { space in
            if let g = entry.glimpse { WidgetFace(glimpse: g, size: size, image: Outdoors.picture(g, size).flatMap { UIImage(contentsOfFile: $0.path) }, wide: space.size.width, high: space.size.height) }
        }.containerBackground(for: .widget) { Color(Soil("wind", hour: 0).earth) }
    }
}

@main struct BeastsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Beasts", provider: Ahead()) { Outdoor(entry: $0) }
            .configurationDisplayName("Beasts").description("Whoever lives there, and what they are up to.").supportedFamilies([.systemSmall, .systemMedium, .systemLarge]).contentMarginsDisabled()
    }
}
