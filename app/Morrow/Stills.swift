// Pictures of somebody, or of a thing, on nothing: for the pages under the grass, for the hand, and for the widget. What is round them is clear, and no
// shadow lies there: the page draws its own.
//
//     let stills = try Stills(renderer.device)
//     let pip = try stills.picture(of: [.somebody(body, sight)], in: sight.box(grown), heading: beast.heading, size: 420)
//     let apple = try stills.picture(ofGift: "ThingKind_Apple", size: 240)
import CoreGraphics
import Metal
import MorrowCore

@MainActor final class Stills {
    private static let format = MTLPixelFormat.bgra8Unorm, depthFormat = MTLPixelFormat.depth32Float, samples = 4, shadow = 768
    /// Its own, since each keeps what it draws next in its own memory.
    let creatures: CreatureRenderer
    private let device: any MTLDevice, queue: any MTLCommandQueue, library: any MTLLibrary, solid: any MTLDepthStencilState, noise: any MTLTexture, sunny: any MTLTexture, own: any MTLTexture
    private var gifts: [String: (corners: any MTLBuffer, indices: any MTLBuffer, count: Int)] = [:], looks: [String: any MTLRenderPipelineState] = [:]

    init(_ device: any MTLDevice) throws {
        guard let q = device.makeCommandQueue(), let l = device.makeDefaultLibrary() else { throw CreatureRenderer.Trouble("there is no Metal here") }
        self.device = device; queue = q; library = l; creatures = try CreatureRenderer(device, l, Self.format, Self.depthFormat, atOnce: 1)
        let d = MTLDepthStencilDescriptor(); d.depthCompareFunction = .lessEqual; d.isDepthWriteEnabled = true; guard let s = device.makeDepthStencilState(descriptor: d) else { throw CreatureRenderer.Trouble("no depth state") }; solid = s
        func map(_ n: Int) throws -> any MTLTexture { let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Self.depthFormat, width: n, height: n, mipmapped: false); d.usage = [.renderTarget, .shaderRead]; d.storageMode = .private; guard let t = device.makeTexture(descriptor: d) else { throw CreatureRenderer.Trouble("no texture") }; return t }
        // Nothing of a country throws a shadow here: its map is as small as it can be, and empty.
        sunny = try map(4); own = try map(Self.shadow)
        let n = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r16Float, width: 256, height: 256, mipmapped: false); n.usage = .shaderRead; n.storageMode = .shared; guard let t = device.makeTexture(descriptor: n) else { throw CreatureRenderer.Trouble("no texture") }
        noisePicture().map { Float16($0) }.withUnsafeBytes { t.replace(region: MTLRegionMake2D(0, 0, 256, 256), mipmapLevel: 0, withBytes: $0.baseAddress!, bytesPerRow: 512) }; noise = t
    }

    /// Whoever it is, seen as the web version shows them in a row: from a little above, and facing half to the right. box: what the picture is to hold.
    func picture(of things: [CreatureRenderer.Thing], in box: (middle: SIMD3<Double>, reach: Double), heading: Double = 0, size: Int, country: String = "wind", hour: Double = 0) throws -> CGImage {
        try draw(things, nil, Frame.still(country: country, hour: hour, at: box.middle, reach: box.reach * 1.02, from: heading - 0.6, above: 0.22), size)
    }
    /// Something one can give: by its kind in the ontology, or as in `Mesh.gifts`.
    func picture(ofGift kind: String, size: Int, hour: Double = 0) throws -> CGImage {
        if gifts[kind] == nil {
            guard let g = Place.gift(kind), let c = g.vertices.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }), let i = g.indices.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }) else { throw CreatureRenderer.Trouble("nothing that is called \(kind)") }
            gifts[kind] = (c, i, g.indices.count)
        }
        let box = Place.gift(kind)!.box; return try draw([], kind, Frame.still(country: "wind", hour: hour, at: box.middle, reach: box.reach * 1.08, from: -0.4, above: 0.3), size)
    }

    /// Its bands come from a shader of its own.
    private static let ball = "ThingKind_Ball"
    private func look(_ corner: String, _ color: String?) throws -> any MTLRenderPipelineState {
        if let p = looks[corner + (color ?? "")] { return p }
        let v = MTLFunctionConstantValues(); var off = false; v.setConstantValue(&off, type: .bool, index: 0); let d = MTLRenderPipelineDescriptor(); d.label = corner; d.vertexFunction = try library.makeFunction(name: corner, constantValues: v); d.depthAttachmentPixelFormat = Self.depthFormat
        if let color { d.fragmentFunction = try library.makeFunction(name: color, constantValues: v); d.colorAttachments[0].pixelFormat = Self.format; d.rasterSampleCount = Self.samples }
        let p = try device.makeRenderPipelineState(descriptor: d); looks[corner + (color ?? "")] = p; return p
    }

    private func draw(_ things: [CreatureRenderer.Thing], _ gift: String?, _ frame: Frame, _ size: Int) throws -> CGImage {
        func texture(_ f: MTLPixelFormat, samples: Int) throws -> any MTLTexture { let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: size, height: size, mipmapped: false); d.usage = .renderTarget; d.storageMode = .private; if samples > 1 { d.textureType = .type2DMultisample; d.sampleCount = samples }; guard let t = device.makeTexture(descriptor: d) else { throw CreatureRenderer.Trouble("no texture") }; return t }
        guard let told = withUnsafeBytes(of: frame, { device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }), let out = device.makeBuffer(length: size * size * 4, options: .storageModeShared), let commands = queue.makeCommandBuffer() else { throw CreatureRenderer.Trouble("no memory") }
        let to = try texture(Self.format, samples: 1), color = try texture(Self.format, samples: Self.samples), depth = try texture(Self.depthFormat, samples: Self.samples), g = gift.flatMap { gifts[$0] }; var slot = UInt32(0)
        try creatures.take(things, turn: 0)
        for map in [sunny, own] {
            let d = MTLRenderPassDescriptor(), a = d.depthAttachment!; a.texture = map; a.loadAction = .clear; a.clearDepth = 1; a.storeAction = .store; guard let e = commands.makeRenderCommandEncoder(descriptor: d) else { throw CreatureRenderer.Trouble("no pass") }
            if map === own {
                e.setDepthStencilState(solid); e.setCullMode(.none); e.setVertexBuffer(told, offset: 0, index: 1); try creatures.cast(e)
                if let g { e.setRenderPipelineState(try look("prop_shadow", nil)); e.setVertexBytes(&slot, length: 4, index: 3); e.setVertexBuffer(g.corners, offset: 0, index: 0); e.drawIndexedPrimitives(type: .triangle, indexCount: g.count, indexType: .uint32, indexBuffer: g.indices, indexBufferOffset: 0) }
            }
            e.endEncoding()
        }
        let d = MTLRenderPassDescriptor(), c = d.colorAttachments[0]!, z = d.depthAttachment!
        c.texture = color; c.resolveTexture = to; c.loadAction = .clear; c.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0); c.storeAction = .multisampleResolve; z.texture = depth; z.loadAction = .clear; z.clearDepth = 1; z.storeAction = .dontCare
        guard let e = commands.makeRenderCommandEncoder(descriptor: d) else { throw CreatureRenderer.Trouble("no pass") }
        e.setDepthStencilState(solid); e.setFrontFacing(.counterClockwise); e.setCullMode(.none); e.setVertexBuffer(told, offset: 0, index: 1); e.setFragmentBuffer(told, offset: 0, index: 1); for (t, i) in [(noise, 0), (sunny, 3), (own, 4)] { e.setFragmentTexture(t, index: i) }
        try creatures.paint(e, samples: Self.samples, lamps: false)
        if let g { e.setRenderPipelineState(try gift == Self.ball ? look("ball_corner", "ball") : look("prop_corner", "paper")); e.setCullMode(.back); e.setVertexBytes(&slot, length: 4, index: 3); e.setVertexBuffer(g.corners, offset: 0, index: 0); e.drawIndexedPrimitives(type: .triangle, indexCount: g.count, indexType: .uint32, indexBuffer: g.indices, indexBufferOffset: 0) }
        try creatures.paintClear(e, samples: Self.samples, lamps: false); e.endEncoding()
        guard let blit = commands.makeBlitCommandEncoder() else { throw CreatureRenderer.Trouble("no memory") }
        blit.copy(from: to, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOriginMake(0, 0, 0), sourceSize: MTLSizeMake(size, size, 1), to: out, destinationOffset: 0, destinationBytesPerRow: size * 4, destinationBytesPerImage: size * size * 4); blit.endEncoding(); commands.commit(); commands.waitUntilCompleted()
        if let e = commands.error { throw e }
        // Where a pixel is half covered, its color is half as much as well: that is what Apple calls premultiplied.
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let from = CGDataProvider(data: Data(bytes: out.contents(), count: size * size * 4) as CFData), let image = CGImage(width: size, height: size, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: size * 4, space: space, bitmapInfo: CGBitmapInfo(rawValue: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue), provider: from, decode: nil, shouldInterpolate: false, intent: .defaultIntent) else { throw CreatureRenderer.Trouble("no image") }
        return image
    }
}
