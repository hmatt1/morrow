// As much of CoreGraphics as `Renderer.image` uses: a picture that is only its bytes.
@_exported import Foundation

public typealias CFData = Data
public final class CGColorSpace: Sendable { public static let sRGB = "sRGB"; public init?(name: String) {} }
public final class CGDataProvider { public let data: Data; public init?(data: CFData) { self.data = data } }
public struct CGBitmapInfo: OptionSet, Sendable { public let rawValue: UInt32; public init(rawValue: UInt32) { self.rawValue = rawValue }; public static let byteOrder32Little = CGBitmapInfo(rawValue: 8192) }
public enum CGImageAlphaInfo: UInt32, Sendable { case none = 0, premultipliedLast, premultipliedFirst, last, first, noneSkipLast, noneSkipFirst }
public enum CGColorRenderingIntent: Sendable { case defaultIntent }
public final class CGImage {
    public let width: Int, height: Int, bytes: Data
    public init?(width: Int, height: Int, bitsPerComponent: Int, bitsPerPixel: Int, bytesPerRow: Int, space: CGColorSpace, bitmapInfo: CGBitmapInfo, provider: CGDataProvider, decode: UnsafePointer<Double>?, shouldInterpolate: Bool, intent: CGColorRenderingIntent) {
        guard provider.data.count == bytesPerRow * height else { return nil }; self.width = width; self.height = height; bytes = provider.data
    }
}
