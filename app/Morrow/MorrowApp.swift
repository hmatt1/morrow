// The screen of the test app. Words lie over the picture, small, and a tap hides them.
import MorrowCore
import SwiftUI

/// Launch arguments, for the workflow: -moments, or -country heath -hour 1 -bare.
enum Asked {
    private static let all = ProcessInfo.processInfo.arguments
    static func has(_ n: String) -> Bool { all.contains("-" + n) }
    static func value(_ n: String) -> String? { all.firstIndex(of: "-" + n).flatMap { $0 + 1 < all.count ? all[$0 + 1] : nil } }
}

@main struct MorrowApp: App {
    var body: some Scene {
        WindowGroup {
            if Asked.has("moments") { Color.black.ignoresSafeArea().task { await Game.takeMoments() } } else { Play() }
        }
    }
}

private struct Stage: UIViewRepresentable {
    let game: Game
    func makeUIView(context: Context) -> StageView { StageView(game) }
    func updateUIView(_ view: StageView, context: Context) {}
}

struct Play: View {
    @State private var game = Game()
    @State private var sheet: Sheet?
    @Environment(\.scenePhase) private var phase
    enum Sheet: String, Identifiable { case change, results, slower; var id: String { rawValue } }

    var body: some View {
        ZStack {
            Stage(game: game).ignoresSafeArea()
            if let t = game.trouble { Text(t).padding().background(.thinMaterial).padding() }
            if !game.bare || game.loading { words }
            if let r = game.run { waiting(r) }
        }
        .foregroundStyle(ink).statusBarHidden().persistentSystemOverlays(.hidden)
        .task {
            var c = Choice(); if let v = Asked.value("country") { c.country = v }; if let v = Asked.value("hour").flatMap(Double.init) { c.hour = v }
            game.begin(c); if Asked.has("bare") { game.bare = true }
        }
        .onChange(of: phase) { _, now in if now == .active { game.back() } else if now == .background || game.run == nil { game.left() } }
        .onChange(of: game.results.first?.id) { _, now in if now != nil { sheet = .results } }
        .onChange(of: game.slowerWords) { _, now in if now != nil { sheet = .slower } }
        .sheet(item: $sheet) { s in
            NavigationStack {
                switch s {
                case .change: Change(game: game)
                case .results: Results(results: game.results)
                case .slower: Said(title: "A slower phone", words: game.slowerWords ?? "")
                }
            }.presentationDetents(s == .change ? [.medium, .large] : [.large])
        }
    }
    private var ink: Color { game.choice.hour < 0.3 ? Color(red: 0.07, green: 0.25, blue: 0.28) : game.choice.hour < 0.75 ? Color(red: 0.29, green: 0.12, blue: 0.2) : Color(red: 1, green: 0.93, blue: 0.73) }

    private var words: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(game.loading ? "The grass is growing." : game.slower.map { "As if it were \($0.work) pictures. \(Slower.each * 3 - $0.spent) s left." } ?? "Tap to hide this.").font(.system(size: 21, design: .serif).italic())
            Text(game.numbers).font(.system(size: 14, design: .serif)).monospacedDigit()
            Spacer()
            HStack {
                word("Ten minutes") { game.start() }
                word("Slower phone") { game.startSlower() }
                word("Change") { sheet = .change }
                word("Results") { sheet = .results }
            }.foregroundStyle(Color(red: 1, green: 0.96, blue: 0.86)).shadow(color: .black.opacity(0.55), radius: 3)
        }.padding(.horizontal, 22).padding(.vertical, 8)
    }
    private func word(_ t: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) { Text(t).font(.system(size: 17, design: .serif).italic()).frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle()) }.disabled(game.loading || game.slower != nil)
    }
    private func waiting(_ r: Run) -> some View {
        VStack {
            Text("\(r.left / 60):\(String(format: "%02d", r.left % 60)) left. Let it lie there, unplugged.").font(.system(size: 15, design: .serif).italic()).monospacedDigit()
            Spacer()
            word("Stop") { game.stop() }.foregroundStyle(Color(red: 1, green: 0.96, blue: 0.86)).shadow(color: .black.opacity(0.55), radius: 3)
        }.padding(.horizontal, 22).padding(.vertical, 8)
    }
}

/// The means at hand if it is too warm.
private struct Change: View {
    @Bindable var game: Game
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Form {
            Section("Where and when") {
                pick("Country", $game.choice.country, [("Wind country", "wind"), ("Ember heath, ground only", "heath")])
                pick("Hour", $game.choice.hour, [("Day", 0), ("Dusk", 0.5), ("Night", 1)])
            }
            Section("If it gets too warm") {
                pick("Grass", $game.choice.blades, [("All of it", 100), ("70%", 70), ("50%", 50), ("35%", 35)])
                pick("Sharpness", $game.choice.sharpness, [("Every pixel", 100), ("85%", 85), ("70%", 70), ("50%", 50)])
                pick("Frames a second", $game.choice.rate, [("60", 60), ("30", 30)])
                pick("Samples at edges", $game.choice.samples, [("4", 4), ("2", 2)])
            }
            Button(game.choice.country == "heath" ? "Send a wave of warmth" : "Send a gust of wind") { game.happen(); dismiss() }
        }.navigationTitle("Change").navigationBarTitleDisplayMode(.inline).toolbar { Button("Done") { dismiss() } }
    }
    private func pick<V: Hashable>(_ title: String, _ to: Binding<V>, _ list: [(String, V)]) -> some View {
        Picker(title, selection: to) { ForEach(list, id: \.1) { Text($0.0).tag($0.1) } }
    }
}

private struct Results: View {
    let results: [Result]
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        List(results) { r in
            VStack(alignment: .leading, spacing: 10) {
                Text(r.title).font(.system(size: 22, design: .serif).italic())
                Text(r.date.formatted(date: .abbreviated, time: .shortened)).foregroundStyle(.secondary)
                Text(r.words); Send(words: r.words)
            }.padding(.vertical, 6)
        }
        .overlay { if results.isEmpty { ContentUnavailableView("Nothing yet", systemImage: "leaf", description: Text("Start the ten minutes, and what comes out is kept here.")) } }
        .navigationTitle("Results").navigationBarTitleDisplayMode(.inline).toolbar { Button("Done") { dismiss() } }
    }
}

private struct Said: View {
    let title, words: String
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ScrollView { VStack(alignment: .leading, spacing: 16) { Text(words); Send(words: words) }.padding().frame(maxWidth: .infinity, alignment: .leading) }
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline).toolbar { Button("Done") { dismiss() } }
    }
}

private struct Send: View {
    let words: String
    @State private var copied = false
    var body: some View {
        HStack(spacing: 24) {
            Button(copied ? "Copied" : "Copy") { UIPasteboard.general.string = words; copied = true }
            ShareLink("Share", item: words)
        }.buttonStyle(.borderless).frame(minHeight: 44)
    }
}
