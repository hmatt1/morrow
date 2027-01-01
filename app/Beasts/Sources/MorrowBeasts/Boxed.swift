// Threads beside the main one have a stack of 512 KB on a phone, whoever grows bodies or lives days ahead on them, and when it is full the app is gone
// without a word. A build for tests copies a large value onto it for nearly every question that somebody asks of it.

/// A large value that is passed on without being copied: it lies in a list of one. For whoever has it nothing changes: it is a value as before.
@propertyWrapper public struct Boxed<T: Sendable>: Sendable {
    private var one: [T]
    public init(wrappedValue: T) { one = [wrappedValue] }
    public var wrappedValue: T { _read { yield one[0] } _modify { yield &one[0] } }
}
