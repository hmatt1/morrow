// Stand-ins for what the app uses of Apple's modules, written from memory of their headers, so that the compiler can read app/Morrow and app/Widget on a PC.
// None of it does anything. What the app uses anew has to be added here, as Apple declares it: check.mjs says what is missing.
@_exported import Foundation
@_exported import Metal
@_exported import CoreGraphics
public typealias CFTimeInterval = Double
// Core Graphics and Core Animation
public protocol CAMetalDrawable: MTLDrawable { var texture: any MTLTexture { get } }
open class CALayer { public init() {} }; public final class CAMetalLayer: CALayer { public var device: (any MTLDevice)?, pixelFormat = MTLPixelFormat.bgra8Unorm, framebufferOnly = true, maximumDrawableCount = 3, isOpaque = true, colorspace: CGColorSpace?, drawableSize = CGSize.zero; public func nextDrawable() -> (any CAMetalDrawable)? { nil } }
public struct CAFrameRateRange { public init(minimum: Float, maximum: Float, preferred: Float) {} }; public struct Selector { public init(_ s: String) {} }
@MainActor public final class CADisplayLink { public init(target: Any, selector: Selector) {}; public func add(to: RunLoop, forMode: RunLoop.Mode) {}; public func invalidate() {}; public var preferredFrameRateRange = CAFrameRateRange(minimum: 0, maximum: 0, preferred: 0), isPaused = false; public var timestamp: CFTimeInterval { 0 } }
// UIKit
@MainActor public final class UIScreen { public var brightness: CGFloat { 0 }; public var nativeScale: CGFloat { 3 } }; @MainActor public final class UIWindowScene { public var screen: UIScreen { UIScreen() } }; @MainActor public final class UIWindow { public var windowScene: UIWindowScene? { nil } }
@MainActor open class UIGestureRecognizer { public init(target: Any?, action: Selector?) {} }; public final class UITapGestureRecognizer: UIGestureRecognizer {}; public final class UIPanGestureRecognizer: UIGestureRecognizer { public func translation(in v: UIView?) -> CGPoint { .zero }; public func setTranslation(_ p: CGPoint, in v: UIView?) {} }
@MainActor open class UIView { public init(frame: CGRect) {}; public required init?(coder: NSCoder) { nil }; open class var layerClass: AnyClass { CALayer.self }; public var layer: CALayer { CALayer() }; public var window: UIWindow? { nil }; public var bounds: CGRect { .zero }; public var isMultipleTouchEnabled = false, accessibilityTraits: UIAccessibilityTraits = [], accessibilityCustomActions: [UIAccessibilityCustomAction]?; open func accessibilityActivate() -> Bool { false }; open func touchesBegan(_ t: Set<UITouch>, with e: UIEvent?) {}; open func touchesMoved(_ t: Set<UITouch>, with e: UIEvent?) {}; open func touchesEnded(_ t: Set<UITouch>, with e: UIEvent?) {}; open func touchesCancelled(_ t: Set<UITouch>, with e: UIEvent?) {}; public var contentScaleFactor: CGFloat = 1, isAccessibilityElement = false, accessibilityLabel: String?; public func addGestureRecognizer(_ g: UIGestureRecognizer) {}; open func didMoveToWindow() {}; open func layoutSubviews() {} }
@MainActor public final class UIDevice { public static let current = UIDevice(); public enum BatteryState { case unknown, unplugged, charging, full }; public var isBatteryMonitoringEnabled = false, batteryState = BatteryState.unknown, systemVersion = "" }; @MainActor public final class UIApplication { public static let shared = UIApplication(); public var isIdleTimerDisabled = false; public func beginBackgroundTask(expirationHandler: (@MainActor @Sendable () -> Void)? = nil) -> UIBackgroundTaskIdentifier { UIBackgroundTaskIdentifier() }; public func endBackgroundTask(_ i: UIBackgroundTaskIdentifier) {}; public nonisolated static var didReceiveMemoryWarningNotification: Notification.Name { Notification.Name("m") } }; @MainActor public final class UIPasteboard { public static let general = UIPasteboard(); public var string: String? }; public final class UIImage: @unchecked Sendable, Equatable { public static func == (a: UIImage, b: UIImage) -> Bool { a === b }; public init(cgImage: CGImage) {}; public func pngData() -> Data? { nil } }
public struct utsname { public init() {}; public var machine = (CChar(0), CChar(0)) }; @discardableResult public func uname(_ u: inout utsname) -> Int32 { 0 }
public extension ProcessInfo { enum ThermalState { case nominal, fair, serious, critical }; var thermalState: ThermalState { .nominal }; var isLowPowerModeEnabled: Bool { false } }
public extension URL { static var documentsDirectory: URL { URL(filePath: "/") }; static var applicationSupportDirectory: URL { URL(filePath: "/") } }

public func CACurrentMediaTime() -> CFTimeInterval { 0 }
@MainActor public class UITouch: NSObject { public func location(in v: UIView?) -> CGPoint { .zero }; public var timestamp: TimeInterval { 0 } }; @MainActor public class UIEvent {}
public struct UIAccessibilityTraits: OptionSet, Sendable { public let rawValue: UInt64; public init(rawValue: UInt64) { self.rawValue = rawValue }; public static let updatesFrequently = UIAccessibilityTraits(rawValue: 1) }
@MainActor public final class UIAccessibilityCustomAction { public let name: String; public init(name: String, actionHandler: ((UIAccessibilityCustomAction) -> Bool)?) { self.name = name } }
@MainActor public enum UIAccessibility { public static var isVoiceOverRunning: Bool { false }; public static var isSwitchControlRunning: Bool { false }; public static var isReduceMotionEnabled: Bool { false } }


public struct UIBackgroundTaskIdentifier: Sendable {}
@MainActor public final class UIImpactFeedbackGenerator { public enum FeedbackStyle { case light, soft, medium, heavy, rigid }; public init(style: FeedbackStyle) {}; public func prepare() {}; public func impactOccurred(intensity: CGFloat) {} }
public final class AVAudioSession: @unchecked Sendable { public static func sharedInstance() -> AVAudioSession { AVAudioSession() }; public struct Category { public static let ambient = Category() }; public func setCategory(_ c: Category) throws {}; public func setActive(_ a: Bool) throws {}; public var sampleRate: Double { 48000 } }
public class AVAudioNode: NSObject {}; public final class AVAudioMixerNode: AVAudioNode {}; public final class AVAudioFormat: NSObject { public init?(standardFormatWithSampleRate: Double, channels: UInt32) {} }
public final class AVAudioEngine: NSObject { public var isRunning: Bool { false }; public func stop() {}; public func attach(_ n: AVAudioNode) {}; public func connect(_ a: AVAudioNode, to: AVAudioNode, format: AVAudioFormat?) {}; public var mainMixerNode: AVAudioMixerNode { AVAudioMixerNode() }; public func prepare() {}; public func start() throws {} }
public struct AudioTimeStamp {}; public struct AudioBuffer { public var mData: UnsafeMutableRawPointer? }; public struct AudioBufferList {}; public typealias AVAudioFrameCount = UInt32; public typealias OSStatus = Int32; public let noErr: Int32 = 0
public struct UnsafeMutableAudioBufferListPointer { public init(_ p: UnsafeMutablePointer<AudioBufferList>) {}; public var count: Int { 2 }; public subscript(_ i: Int) -> AudioBuffer { AudioBuffer() } }
public final class AVAudioSourceNode: AVAudioNode { public init(format: AVAudioFormat, renderBlock: @escaping (UnsafeMutablePointer<Bool>, UnsafePointer<AudioTimeStamp>, AVAudioFrameCount, UnsafeMutablePointer<AudioBufferList>) -> OSStatus) {} }
public extension NSNotification.Name { static let AVAudioEngineConfigurationChange = NSNotification.Name("c") }

// What the game itself asks of Metal, and the software renderer doesn't need.
public enum MTLCommandBufferStatus: Sendable { case completed, error }
public protocol MTLDrawable: AnyObject { var presentedTime: CFTimeInterval { get }; func addPresentedHandler(_ b: @escaping @Sendable (any MTLDrawable) -> Void) }
public extension MTLCommandBuffer { var status: MTLCommandBufferStatus { .completed }; func addCompletedHandler(_ b: @escaping @Sendable (any MTLCommandBuffer) -> Void) {}; func present(_ d: any MTLDrawable) {} }

public class UNNotificationTrigger {}; public final class UNTimeIntervalNotificationTrigger: UNNotificationTrigger { public init(timeInterval: TimeInterval, repeats: Bool) {} }
public final class UNNotificationSound: @unchecked Sendable { public static let `default` = UNNotificationSound() }
public class UNNotificationContent {}; public final class UNMutableNotificationContent: UNNotificationContent { public var title = "", body = "", sound: UNNotificationSound?; public override init() {} }
public final class UNNotificationRequest { public init(identifier: String, content: UNNotificationContent, trigger: UNNotificationTrigger?) {} }
public enum UNAuthorizationStatus: Sendable { case notDetermined, denied, authorized }; public final class UNNotificationSettings: @unchecked Sendable { public var authorizationStatus: UNAuthorizationStatus { .denied } }
public struct UNAuthorizationOptions: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let alert = UNAuthorizationOptions(rawValue: 1), sound = UNAuthorizationOptions(rawValue: 2) }
public final class UNUserNotificationCenter: @unchecked Sendable { public static func current() -> UNUserNotificationCenter { .init() }; public func removeAllPendingNotificationRequests() {}; public func removeAllDeliveredNotifications() {}; public func add(_ r: UNNotificationRequest, withCompletionHandler: (@Sendable ((any Error)?) -> Void)? = nil) {}; public func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool { false }; public func notificationSettings() async -> UNNotificationSettings { .init() } }
public final class WidgetCenter: @unchecked Sendable { public static let shared = WidgetCenter(); public func reloadAllTimelines() {} }

public extension FileManager { func containerURL(forSecurityApplicationGroupIdentifier: String) -> URL? { nil } }; public extension UIImage { convenience init?(contentsOfFile: String) { return nil } }
public extension UIImage { func jpegData(compressionQuality: CGFloat) -> Data? { nil } }; public extension UIApplication { enum State { case active, inactive, background }; var applicationState: State { .active } }
public extension UIApplication { nonisolated static var openNotificationSettingsURLString: String { "" }; func open(_ u: URL) {} }

public extension UIApplication { static let openSettingsURLString = "app-settings:" }
