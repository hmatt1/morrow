// A module named Metal for a PC without one: as much of Apple's as the app uses, with the same names. So Renderer.swift and CreatureRenderer.swift
// run here as they are. Every call is done at once. Apple's rules that are easy to break unseen are checked, and break the run.
import CSoft
import Foundation

func must(_ ok: Bool, _ why: @autoclosure () -> String) { if !ok { fatalError("Metal wouldn't take this: " + why()) } }

public enum MTLPixelFormat: Sendable { case invalid, bgra8Unorm, depth32Float, r16Float, rgba16Float, rg8Unorm, r8Unorm, rgba8Unorm, rgba32Float
    var bytes: Int { switch self { case .invalid: 0; case .bgra8Unorm, .depth32Float, .rgba8Unorm: 4; case .r16Float, .rg8Unorm: 2; case .r8Unorm: 1; case .rgba16Float: 8; case .rgba32Float: 16 } } }
public enum MTLStorageMode: Sendable { case shared, `private`, memoryless }
public enum MTLCompareFunction: Sendable { case never, less, equal, lessEqual, greater, always }
public enum MTLFunctionType: Sendable { case vertex, fragment }
public enum MTLDataType: Sendable { case bool, float, uint }
public enum MTLTextureType: Sendable { case type2D, type2DMultisample }
public enum MTLLoadAction: Sendable { case dontCare, load, clear }
public enum MTLStoreAction: Sendable { case dontCare, store, multisampleResolve }
public enum MTLWinding: Sendable { case clockwise, counterClockwise }
public enum MTLCullMode: Sendable { case none, front, back }
public enum MTLPrimitiveType: Sendable { case triangle, triangleStrip }
public enum MTLIndexType: Sendable { case uint16, uint32 }
public enum MTLBlendFactor: Sendable { case zero, one, sourceAlpha, oneMinusSourceAlpha }
public struct MTLTextureUsage: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let shaderRead = Self(rawValue: 1), renderTarget = Self(rawValue: 4) }
public struct MTLResourceOptions: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let storageModeShared = Self([]), storageModePrivate = Self(rawValue: 32) }
public struct MTLOrigin: Sendable { public var x, y, z: Int }
public struct MTLSize: Sendable { public var width, height, depth: Int }
public struct MTLRegion: Sendable { public var origin: MTLOrigin, size: MTLSize }
public struct MTLClearColor: Sendable { public var red, green, blue, alpha: Double; public init(red: Double, green: Double, blue: Double, alpha: Double) { self.red = red; self.green = green; self.blue = blue; self.alpha = alpha } }
public struct MTLViewport: Sendable { public var originX, originY, width, height, znear, zfar: Double; public init(originX: Double, originY: Double, width: Double, height: Double, znear: Double, zfar: Double) { self.originX = originX; self.originY = originY; self.width = width; self.height = height; self.znear = znear; self.zfar = zfar } }
public struct MTLScissorRect: Sendable { public var x, y, width, height: Int; public init(x: Int, y: Int, width: Int, height: Int) { self.x = x; self.y = y; self.width = width; self.height = height } }
public func MTLClearColorMake(_ r: Double, _ g: Double, _ b: Double, _ a: Double) -> MTLClearColor { MTLClearColor(red: r, green: g, blue: b, alpha: a) }
public func MTLOriginMake(_ x: Int, _ y: Int, _ z: Int) -> MTLOrigin { MTLOrigin(x: x, y: y, z: z) }
public func MTLSizeMake(_ w: Int, _ h: Int, _ d: Int) -> MTLSize { MTLSize(width: w, height: h, depth: d) }
public func MTLRegionMake2D(_ x: Int, _ y: Int, _ w: Int, _ h: Int) -> MTLRegion { MTLRegion(origin: MTLOriginMake(x, y, 0), size: MTLSizeMake(w, h, 1)) }

public protocol MTLBuffer: AnyObject { var length: Int { get }; var label: String? { get set }; func contents() -> UnsafeMutableRawPointer }
public protocol MTLTexture: AnyObject { var width: Int { get }; var height: Int { get }; var pixelFormat: MTLPixelFormat { get }; var label: String? { get set }; func replace(region: MTLRegion, mipmapLevel: Int, withBytes: UnsafeRawPointer, bytesPerRow: Int) }
public protocol MTLFunction: AnyObject, Sendable { var name: String { get } }
public protocol MTLLibrary: AnyObject, Sendable { func makeFunction(name: String, constantValues: MTLFunctionConstantValues) throws -> any MTLFunction; func makeFunction(name: String) -> (any MTLFunction)? }
public protocol MTLRenderPipelineState: AnyObject, Sendable {}
public protocol MTLDepthStencilState: AnyObject, Sendable {}
public protocol MTLDevice: AnyObject, Sendable {
    func makeCommandQueue() -> (any MTLCommandQueue)?; func makeDefaultLibrary() -> (any MTLLibrary)?; func makeDepthStencilState(descriptor: MTLDepthStencilDescriptor) -> (any MTLDepthStencilState)?
    func makeTexture(descriptor: MTLTextureDescriptor) -> (any MTLTexture)?; func makeBuffer(length: Int, options: MTLResourceOptions) -> (any MTLBuffer)?; func makeBuffer(bytes: UnsafeRawPointer, length: Int, options: MTLResourceOptions) -> (any MTLBuffer)?
    func makeRenderPipelineState(descriptor: MTLRenderPipelineDescriptor) throws -> any MTLRenderPipelineState
}
public protocol MTLCommandQueue: AnyObject, Sendable { func makeCommandBuffer() -> (any MTLCommandBuffer)? }
public protocol MTLCommandBuffer: AnyObject { var error: (any Error)? { get }; func makeRenderCommandEncoder(descriptor: MTLRenderPassDescriptor) -> (any MTLRenderCommandEncoder)?; func makeBlitCommandEncoder() -> (any MTLBlitCommandEncoder)?; func commit(); func waitUntilCompleted() }
public protocol MTLBlitCommandEncoder: AnyObject {
    func generateMipmaps(for: any MTLTexture); func endEncoding()
    func copy(from: any MTLBuffer, sourceOffset: Int, sourceBytesPerRow: Int, sourceBytesPerImage: Int, sourceSize: MTLSize, to: any MTLTexture, destinationSlice: Int, destinationLevel: Int, destinationOrigin: MTLOrigin)
    func copy(from: any MTLTexture, sourceSlice: Int, sourceLevel: Int, sourceOrigin: MTLOrigin, sourceSize: MTLSize, to: any MTLBuffer, destinationOffset: Int, destinationBytesPerRow: Int, destinationBytesPerImage: Int)
}
public protocol MTLRenderCommandEncoder: AnyObject {
    var label: String? { get set }; func endEncoding(); func setRenderPipelineState(_: any MTLRenderPipelineState); func setDepthStencilState(_: (any MTLDepthStencilState)?); func setCullMode(_: MTLCullMode); func setFrontFacing(_: MTLWinding); func setViewport(_: MTLViewport); func setScissorRect(_: MTLScissorRect); func pushDebugGroup(_: String); func popDebugGroup()
    func setVertexBuffer(_: (any MTLBuffer)?, offset: Int, index: Int); func setFragmentBuffer(_: (any MTLBuffer)?, offset: Int, index: Int); func setVertexBytes(_: UnsafeRawPointer, length: Int, index: Int); func setFragmentBytes(_: UnsafeRawPointer, length: Int, index: Int)
    func setVertexTexture(_: (any MTLTexture)?, index: Int); func setFragmentTexture(_: (any MTLTexture)?, index: Int)
    func drawPrimitives(type: MTLPrimitiveType, vertexStart: Int, vertexCount: Int, instanceCount: Int)
    func drawIndexedPrimitives(type: MTLPrimitiveType, indexCount: Int, indexType: MTLIndexType, indexBuffer: any MTLBuffer, indexBufferOffset: Int, instanceCount: Int)
}
extension MTLRenderCommandEncoder {
    public func drawPrimitives(type: MTLPrimitiveType, vertexStart: Int, vertexCount: Int) { drawPrimitives(type: type, vertexStart: vertexStart, vertexCount: vertexCount, instanceCount: 1) }
    public func drawIndexedPrimitives(type: MTLPrimitiveType, indexCount: Int, indexType: MTLIndexType, indexBuffer: any MTLBuffer, indexBufferOffset: Int) { drawIndexedPrimitives(type: type, indexCount: indexCount, indexType: indexType, indexBuffer: indexBuffer, indexBufferOffset: indexBufferOffset, instanceCount: 1) }
}

public final class MTLDepthStencilDescriptor { public var depthCompareFunction = MTLCompareFunction.always, isDepthWriteEnabled = false; public init() {} }
public final class MTLFunctionConstantValues { var values: [Int: Bool] = [:]; public init() {}
    public func setConstantValue(_ v: UnsafeRawPointer, type: MTLDataType, index: Int) { must(type == .bool, "only bools are known here"); values[index] = v.load(as: Bool.self) } }
public final class MTLTextureDescriptor {
    public var pixelFormat = MTLPixelFormat.invalid, width = 1, height = 1, mipmapLevelCount = 1, usage = MTLTextureUsage.shaderRead, storageMode = MTLStorageMode.shared, textureType = MTLTextureType.type2D, sampleCount = 1; public init() {}
    public static func texture2DDescriptor(pixelFormat: MTLPixelFormat, width: Int, height: Int, mipmapped: Bool) -> MTLTextureDescriptor { let d = MTLTextureDescriptor(); d.pixelFormat = pixelFormat; d.width = width; d.height = height; if mipmapped { d.mipmapLevelCount = Int(log2(Double(max(width, height)))) + 1 }; return d }
}
public final class MTLRenderPipelineColorAttachmentDescriptor { public var pixelFormat = MTLPixelFormat.invalid, isBlendingEnabled = false, sourceRGBBlendFactor = MTLBlendFactor.one, destinationRGBBlendFactor = MTLBlendFactor.zero, sourceAlphaBlendFactor = MTLBlendFactor.one, destinationAlphaBlendFactor = MTLBlendFactor.zero }
public final class MTLRenderPipelineColorAttachmentDescriptorArray { var all = (0..<8).map { _ in MTLRenderPipelineColorAttachmentDescriptor() }; public subscript(i: Int) -> MTLRenderPipelineColorAttachmentDescriptor! { all[i] } }
public final class MTLRenderPipelineDescriptor { public var label: String?, vertexFunction: (any MTLFunction)?, fragmentFunction: (any MTLFunction)?, depthAttachmentPixelFormat = MTLPixelFormat.invalid, rasterSampleCount = 1, isAlphaToCoverageEnabled = false; public let colorAttachments = MTLRenderPipelineColorAttachmentDescriptorArray(); public init() {} }
public class MTLRenderPassAttachmentDescriptor { public var texture: (any MTLTexture)?, resolveTexture: (any MTLTexture)?, loadAction = MTLLoadAction.dontCare, storeAction = MTLStoreAction.store }
public final class MTLRenderPassColorAttachmentDescriptor: MTLRenderPassAttachmentDescriptor { public var clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1) }
public final class MTLRenderPassDepthAttachmentDescriptor: MTLRenderPassAttachmentDescriptor { public var clearDepth = 1.0 }
public final class MTLRenderPassColorAttachmentDescriptorArray { var all = (0..<8).map { _ in MTLRenderPassColorAttachmentDescriptor() }; public subscript(i: Int) -> MTLRenderPassColorAttachmentDescriptor! { all[i] } }
public final class MTLRenderPassDescriptor { public let colorAttachments = MTLRenderPassColorAttachmentDescriptorArray(); public var depthAttachment: MTLRenderPassDepthAttachmentDescriptor! = MTLRenderPassDepthAttachmentDescriptor(); public init() {} }

// What does it.

struct NotThere: Error, CustomStringConvertible { let description: String }
final class Memory: MTLBuffer { let length: Int, p: UnsafeMutableRawPointer; var label: String?; init(_ n: Int) { must(n > 0, "a buffer of no length"); length = n; p = .allocate(byteCount: n, alignment: 256); memset(p, 0, n) }; deinit { p.deallocate() }; func contents() -> UnsafeMutableRawPointer { p } }
final class Picture: MTLTexture {
    let width, height, samples, levels: Int, pixelFormat: MTLPixelFormat, mode: MTLStorageMode, usage: MTLTextureUsage; var label: String?
    /// Colors as bytes, depths and everything that is read as floats. What is drawn and then read has both (`readable`).
    let bytes: UnsafeMutablePointer<UInt8>?, floats: [UnsafeMutablePointer<Float>], seen: UnsafeMutablePointer<SoftPicture>
    init(_ d: MTLTextureDescriptor) {
        width = d.width; height = d.height; samples = d.sampleCount; levels = d.mipmapLevelCount; pixelFormat = d.pixelFormat; mode = d.storageMode; usage = d.usage; let n = width * height * samples, isColor = d.pixelFormat == .bgra8Unorm
        bytes = isColor ? .allocate(capacity: n * 4) : nil; seen = .allocate(capacity: 1); var s = SoftPicture(); s.w = Int32(d.width); s.h = Int32(d.height); s.levels = Int32(d.mipmapLevelCount); var l: [UnsafeMutablePointer<Float>] = []
        if !isColor || (d.usage.contains(.shaderRead) && samples == 1) { for k in 0..<levels { let m = max(1, width >> k) * max(1, height >> k) * samples * (d.pixelFormat == .depth32Float ? 1 : 4), q = UnsafeMutablePointer<Float>.allocate(capacity: m); q.initialize(repeating: 0, count: m); l.append(q); withUnsafeMutableBytes(of: &s.level) { $0.bindMemory(to: UnsafePointer<Float>?.self)[k] = UnsafePointer(q) } } }
        floats = l; seen.initialize(to: s)
    }
    /// What was drawn into it can be read from now on.
    func open() { guard let b = bytes, let to = floats.first else { return }; for i in 0..<(width * height) { to[i * 4] = Float(b[i * 4 + 2]) / 255; to[i * 4 + 1] = Float(b[i * 4 + 1]) / 255; to[i * 4 + 2] = Float(b[i * 4]) / 255; to[i * 4 + 3] = Float(b[i * 4 + 3]) / 255 } }
    deinit { bytes?.deallocate(); floats.forEach { $0.deallocate() }; seen.deallocate() }
    func put(_ from: UnsafeRawPointer, _ row: Int, _ r: MTLRegion, _ level: Int) {
        let w = max(1, width >> level), to = floats[level]; var line = [Float](repeating: 0, count: r.size.width * 4)
        for y in 0..<r.size.height {
            let a = from + y * row, n = r.size.width
            switch pixelFormat {
            case .r16Float: soft_from_half(a, &line, Int64(n)); for x in stride(from: n - 1, through: 0, by: -1) { let v = line[x]; line[x * 4] = v; line[x * 4 + 1] = 0; line[x * 4 + 2] = 0; line[x * 4 + 3] = 1 }
            case .rgba16Float: soft_from_half(a, &line, Int64(n * 4))
            case .rgba32Float: for x in 0..<(n * 4) { line[x] = a.loadUnaligned(fromByteOffset: x * 4, as: Float.self) }
            case .rg8Unorm: for x in 0..<n { line[x * 4] = Float(a.load(fromByteOffset: x * 2, as: UInt8.self)) / 255; line[x * 4 + 1] = Float(a.load(fromByteOffset: x * 2 + 1, as: UInt8.self)) / 255; line[x * 4 + 2] = 0; line[x * 4 + 3] = 1 }
            case .r8Unorm: for x in 0..<n { line[x * 4] = Float(a.load(fromByteOffset: x, as: UInt8.self)) / 255; line[x * 4 + 3] = 1 }
            default: must(false, "\(pixelFormat) can't be filled here")
            }
            (to + ((r.origin.y + y) * w + r.origin.x) * 4).update(from: line, count: n * 4)
        }
    }
    func replace(region: MTLRegion, mipmapLevel: Int, withBytes: UnsafeRawPointer, bytesPerRow: Int) { must(mode == .shared, "replace in a texture that isn't shared"); must(bytesPerRow >= region.size.width * pixelFormat.bytes, "rows that are too short"); put(withBytes, bytesPerRow, region, mipmapLevel) }
}
final class Shader: MTLFunction { let name: String, number: Int32, constants: [Int: Bool]; init(_ n: String, _ i: Int32, _ c: [Int: Bool]) { name = n; number = i; constants = c } }
final class Library: MTLLibrary {
    func makeFunction(name: String, constantValues: MTLFunctionConstantValues) throws -> any MTLFunction { let n = soft_find(name); if n < 0 { throw NotThere(description: "no shader named \(name)") }; return Shader(name, n, constantValues.values) }
    func makeFunction(name: String) -> (any MTLFunction)? { let n = soft_find(name); return n < 0 ? nil : Shader(name, n, [:]) }
}
final class Pipeline: MTLRenderPipelineState { let corner, pixel: Int32, constants: [Int: Bool], samples: Int, coverage, mixes: Bool, color, depth: MTLPixelFormat, name: String
    init(_ d: MTLRenderPipelineDescriptor) { let v = d.vertexFunction as! Shader, f = d.fragmentFunction as! Shader?, c = d.colorAttachments[0]!; corner = v.number; pixel = f?.number ?? -1; constants = v.constants.merging(f?.constants ?? [:]) { $1 }; samples = d.rasterSampleCount; coverage = d.isAlphaToCoverageEnabled; mixes = c.isBlendingEnabled; color = c.pixelFormat; depth = d.depthAttachmentPixelFormat; name = d.label ?? v.name
        if mixes { must(c.sourceRGBBlendFactor == .sourceAlpha && c.destinationRGBBlendFactor == .oneMinusSourceAlpha, "only one way of mixing is known here") } } }
final class DepthState: MTLDepthStencilState { let compare: MTLCompareFunction, writes: Bool; init(_ d: MTLDepthStencilDescriptor) { compare = d.depthCompareFunction; writes = d.isDepthWriteEnabled; must(compare == .lessEqual, "only lessEqual is known here") } }

final class Device: MTLDevice {
    func makeCommandQueue() -> (any MTLCommandQueue)? { Queue() }
    func makeDefaultLibrary() -> (any MTLLibrary)? { Library() }
    func makeDepthStencilState(descriptor d: MTLDepthStencilDescriptor) -> (any MTLDepthStencilState)? { DepthState(d) }
    func makeTexture(descriptor d: MTLTextureDescriptor) -> (any MTLTexture)? { Picture(d) }
    func makeBuffer(length: Int, options: MTLResourceOptions) -> (any MTLBuffer)? { Memory(length) }
    func makeBuffer(bytes: UnsafeRawPointer, length: Int, options: MTLResourceOptions) -> (any MTLBuffer)? { let m = Memory(length); memcpy(m.p, bytes, length); return m }
    func makeRenderPipelineState(descriptor d: MTLRenderPipelineDescriptor) throws -> any MTLRenderPipelineState { guard d.vertexFunction != nil else { throw NotThere(description: "no vertex function") }; return Pipeline(d) }
}
public func MTLCreateSystemDefaultDevice() -> (any MTLDevice)? { Device() }
final class Queue: MTLCommandQueue { func makeCommandBuffer() -> (any MTLCommandBuffer)? { Commands() } }
final class Commands: MTLCommandBuffer {
    var error: (any Error)?; private var open = 0
    func makeRenderCommandEncoder(descriptor: MTLRenderPassDescriptor) -> (any MTLRenderCommandEncoder)? { Painter(descriptor) }
    func makeBlitCommandEncoder() -> (any MTLBlitCommandEncoder)? { Copier() }
    func commit() {}
    func waitUntilCompleted() {}
}
final class Copier: MTLBlitCommandEncoder {
    func endEncoding() {}
    func generateMipmaps(for t: any MTLTexture) {
        let p = t as! Picture; for l in 1..<max(1, p.levels) { let (w, h, a, b) = (max(1, p.width >> l), max(1, p.height >> l), max(1, p.width >> (l - 1)), max(1, p.height >> (l - 1))), from = p.floats[l - 1], to = p.floats[l]
            for y in 0..<h { for x in 0..<w { for c in 0..<4 { func at(_ i: Int, _ j: Int) -> Float { from[(min(b - 1, y * 2 + j) * a + min(a - 1, x * 2 + i)) * 4 + c] }; to[(y * w + x) * 4 + c] = (at(0, 0) + at(1, 0) + at(0, 1) + at(1, 1)) / 4 } } } }
    }
    func copy(from b: any MTLBuffer, sourceOffset: Int, sourceBytesPerRow: Int, sourceBytesPerImage: Int, sourceSize s: MTLSize, to t: any MTLTexture, destinationSlice: Int, destinationLevel: Int, destinationOrigin o: MTLOrigin) {
        must(sourceOffset + sourceBytesPerRow * s.height <= b.length, "a copy from beyond the end of a buffer"); (t as! Picture).put(b.contents() + sourceOffset, sourceBytesPerRow, MTLRegion(origin: o, size: s), destinationLevel)
    }
    func copy(from t: any MTLTexture, sourceSlice: Int, sourceLevel: Int, sourceOrigin o: MTLOrigin, sourceSize s: MTLSize, to b: any MTLBuffer, destinationOffset: Int, destinationBytesPerRow: Int, destinationBytesPerImage: Int) {
        let p = t as! Picture; must(destinationOffset + destinationBytesPerRow * s.height <= b.length, "a copy beyond the end of a buffer"); for y in 0..<s.height { memcpy(b.contents() + destinationOffset + y * destinationBytesPerRow, p.bytes! + ((o.y + y) * p.width + o.x) * 4, s.width * 4) }
    }
}
final class Painter: MTLRenderCommandEncoder {
    var label: String?; private let pass: MTLRenderPassDescriptor, color, depth: Picture?, samples: Int
    private var pipeline: Pipeline?, state: DepthState?, cull = MTLCullMode.none, winding = MTLWinding.clockwise, over = false
    private var vb = [(Memory, Int)?](repeating: nil, count: 16), fb = [(Memory, Int)?](repeating: nil, count: 16), vt = [Picture?](repeating: nil, count: 16), ft = [Picture?](repeating: nil, count: 16)
    init(_ d: MTLRenderPassDescriptor) {
        pass = d; color = d.colorAttachments[0]!.texture as! Picture?; depth = d.depthAttachment.texture as! Picture?; samples = (color ?? depth)!.samples
        if let c = color { must(c.usage.contains(.renderTarget), "a picture that isn't a render target"); must(depth == nil || depth!.width == c.width && depth!.samples == c.samples, "color and depth of different size"); let k = d.colorAttachments[0]!.clearColor, n = c.width * c.height * samples
            if d.colorAttachments[0]!.loadAction == .clear { let v: [UInt8] = [k.blue, k.green, k.red, k.alpha].map { UInt8($0 * 255) }; for i in 0..<n { for j in 0..<4 { c.bytes![i * 4 + j] = v[j] } } } }
        if let z = depth, d.depthAttachment.loadAction == .clear { z.floats[0].update(repeating: Float(d.depthAttachment.clearDepth), count: z.width * z.height * samples) }
    }
    func pushDebugGroup(_: String) {}
    func popDebugGroup() {}
    func endEncoding() {
        must(!over, "a pass that ends twice"); over = true
        if let c = color, pass.colorAttachments[0]!.storeAction == .store { c.open() }
        guard let c = color, let to = pass.colorAttachments[0]!.resolveTexture as! Picture? else { return }
        must(pass.colorAttachments[0]!.storeAction == .multisampleResolve, "nothing is resolved"); must(to.width == c.width && to.height == c.height, "resolved into another size")
        let a = c.bytes!, b = to.bytes!, s = samples; for i in 0..<(c.width * c.height) { for j in 0..<4 { var v = s / 2; for k in 0..<s { v += Int(a[(i * s + k) * 4 + j]) }; b[i * 4 + j] = UInt8(v / s) } }
    }
    func setRenderPipelineState(_ p: any MTLRenderPipelineState) { let p = p as! Pipeline; must(p.samples == samples, "\(p.name) is made for \(p.samples) samples and the pass has \(samples)"); must((p.pixel >= 0) == (color != nil), "\(p.name): color or not"); must(p.depth == (depth?.pixelFormat ?? .invalid), "\(p.name): another depth"); pipeline = p }
    func setDepthStencilState(_ s: (any MTLDepthStencilState)?) { state = s as! DepthState? }
    func setCullMode(_ c: MTLCullMode) { cull = c }
    func setFrontFacing(_ w: MTLWinding) { winding = w }
    private var view: MTLViewport?, cut: MTLScissorRect?
    func setViewport(_ v: MTLViewport) { must(v.znear == 0 && v.zfar == 1, "only depths from 0 to 1 are known here"); view = v }
    func setScissorRect(_ r: MTLScissorRect) { let t = (color ?? depth)!; must(r.x >= 0 && r.y >= 0 && r.x + r.width <= t.width && r.y + r.height <= t.height, "a scissor beyond the picture"); cut = r }
    private func own(_ p: UnsafeRawPointer, _ n: Int) -> (Memory, Int) { must(n <= 4096, "more than 4 KB of bytes"); let m = Memory(n); memcpy(m.p, p, n); return (m, 0) }
    private func at(_ b: (any MTLBuffer)?, _ o: Int) -> (Memory, Int)? { guard let b else { return nil }; must(o % 256 == 0 || o % 4 == 0 && o < b.length, "an offset of \(o)"); must(o < b.length, "an offset beyond the end"); return (b as! Memory, o) }
    func setVertexBuffer(_ b: (any MTLBuffer)?, offset: Int, index: Int) { vb[index] = at(b, offset) }
    func setFragmentBuffer(_ b: (any MTLBuffer)?, offset: Int, index: Int) { fb[index] = at(b, offset) }
    func setVertexBytes(_ p: UnsafeRawPointer, length: Int, index: Int) { vb[index] = own(p, length) }
    func setFragmentBytes(_ p: UnsafeRawPointer, length: Int, index: Int) { fb[index] = own(p, length) }
    func setVertexTexture(_ t: (any MTLTexture)?, index: Int) { vt[index] = t as! Picture? }
    func setFragmentTexture(_ t: (any MTLTexture)?, index: Int) { ft[index] = t as! Picture? }
    func drawPrimitives(type: MTLPrimitiveType, vertexStart: Int, vertexCount: Int, instanceCount: Int) { draw(type, vertexStart, vertexCount, nil, 0, instanceCount) }
    func drawIndexedPrimitives(type: MTLPrimitiveType, indexCount: Int, indexType: MTLIndexType, indexBuffer: any MTLBuffer, indexBufferOffset: Int, instanceCount: Int) {
        let size = indexType == .uint16 ? 2 : 4; must(indexBufferOffset + indexCount * size <= indexBuffer.length, "indices beyond the end"); draw(type, 0, indexCount, indexBuffer.contents() + indexBufferOffset, size, instanceCount)
    }
    private func draw(_ type: MTLPrimitiveType, _ first: Int, _ count: Int, _ indices: UnsafeRawPointer?, _ size: Int, _ many: Int) {
        must(!over, "drawing after the end"); guard let p = pipeline, count > 0 else { return }; must(many > 0, "\(p.name): nobody to draw")
        let target = (color ?? depth)!; var c = SoftCall(); c.corner = p.corner; c.pixel = p.pixel; c.w = Int32(target.width); c.h = Int32(target.height); c.samples = Int32(samples); c.color = color?.bytes; c.depth = depth?.floats[0]; c.write_depth = state?.writes ?? false; c.coverage = p.coverage; c.mixes = p.mixes; c.front_is_ccw = winding == .counterClockwise; c.cull = cull == .none ? 0 : cull == .front ? 1 : 2
        let v = view ?? MTLViewport(originX: 0, originY: 0, width: Double(target.width), height: Double(target.height), znear: 0, zfar: 1), k = cut ?? MTLScissorRect(x: 0, y: 0, width: target.width, height: target.height); c.view = (v.originX, v.originY, v.width, v.height); c.cut = (Int32(k.x), Int32(k.y), Int32(k.width), Int32(k.height))
        c.strip = type == .triangleStrip; c.first = Int32(first); c.count = Int32(count); c.instances = Int32(many); c.indices = indices; c.index_size = Int32(size)
        func put<T, V>(_ t: inout T, _ i: Int, _ v: V) { withUnsafeMutableBytes(of: &t) { $0.bindMemory(to: V.self)[i] = v } }
        for i in 0..<16 { put(&c.constants, i, p.constants[i] ?? false); put(&c.corner_buffer, i, vb[i].map { UnsafeRawPointer($0.0.p + $0.1) }); put(&c.pixel_buffer, i, fb[i].map { UnsafeRawPointer($0.0.p + $0.1) }); put(&c.corner_picture, i, vt[i].map { UnsafePointer($0.seen) }); put(&c.pixel_picture, i, ft[i].map { UnsafePointer($0.seen) }) }
        soft_draw(&c)
    }
}

/// For the tools here: what was drawn, as BGRA.
public func pixels(of t: any MTLTexture) -> Data { let p = t as! Picture; return Data(bytes: p.bytes!, count: p.width * p.height * 4) }
public func strayed() -> (times: Int, in: String) { (Int(soft_strayed()), String(cString: soft_strayed_in())) }
