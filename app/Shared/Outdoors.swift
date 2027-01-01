// Where the app puts down what its widget shows: one small file and a few pictures, in the folder that only the two of them share.
import Foundation
import MorrowCore

enum Outdoors {
    /// What it is called is said in App.xcconfig, and comes here by way of Info.plist. Nil as long as the app isn't signed for it, as in the simulator.
    static let folder: URL? = (Bundle.main.object(forInfoDictionaryKey: "AppGroup") as? String).flatMap { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) }?.appending(path: "Widget")
    static func read() -> Outside? { folder.flatMap { try? JSONDecoder().decode(Outside.self, from: Data(contentsOf: $0.appending(path: Outside.file))) }.flatMap { $0.version == Outside.version ? $0 : nil } }
    static func picture(_ g: Glimpse, _ size: String) -> URL? { folder?.appending(path: Outside.picture(g, size)) }
}
