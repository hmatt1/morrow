// Draws a `Picture` with Metal. It knows passes, pipelines and memory, and nothing of what happens in the world.
//
// Passes, in this order, all in one command buffer:
//   1  new footprints into their texture
//   2  the country's shadow map, only when the light or the place has moved. Some countries have a wide one as well, below it in the same texture
//   3  the small shadow map of whoever lives there, in every picture
//      where still water mirrors what stands in it: that, from below the water (Kit/Scenes.swift)
//   4  the picture, in one pass from beginning to end: solid things, sky, clouds. Its samples and its depth never leave the GPU's tiles
import CoreGraphics
import Metal
import MorrowCore
import QuartzCore

/// A place with everything that takes long, made beside the main thread.
struct Load: Sendable {
    let place: Place
    fileprivate let land: [Float16], cracks: [UInt8], plates: [Float]
    nonisolated init(_ id: String) {
        place = Place.make(id); land = place.land.slopes().map { Float16($0) }; cracks = place.crust?.map() ?? []; plates = place.crust?.points() ?? []
    }
}

@MainActor final class Renderer {
    struct Trouble: Error, CustomStringConvertible { let description: String; init(_ d: String) { description = d } }
    /// Pictures on their way to the screen at the same time.
    static let atOnce = 3
    private static let samples = 4
    private static let format = MTLPixelFormat.bgra8Unorm, depthFormat = MTLPixelFormat.depth32Float

    let device: any MTLDevice
    private let queue: any MTLCommandQueue, library: any MTLLibrary, solid: any MTLDepthStencilState, behind: any MTLDepthStencilState
    private let noise: any MTLTexture, own: any MTLTexture
    private var shade: any MTLTexture
    /// Where in `told` the frame lies once more, with the wide shadow map in place of the sharp one: for whatever throws its shadow into that.
    private static let wideAt = (MemoryLayout<Frame>.stride + 255) & ~255
    /// For each picture on its way: what the shaders are told, and new footprints.
    private let told: [any MTLBuffer], steps: [any MTLBuffer]
    /// And what has another shape each time: first the cloth, then seeds, then birds.
    private let moving: [any MTLBuffer]
    private static let seedsAt = 12288, birdsAt = 14336, movingLength = 16384
    /// Somebody, who is the same in every country.
    private let body: (skin: any MTLBuffer, poses: any MTLBuffer, indices: any MTLBuffer, count: Int, many: Int)
    /// What only one country has.
    private let scenes: Scenes
    /// Whoever lives there.
    let creatures: CreatureRenderer
    private var turn = 0, here: Here?, looks: [String: any MTLRenderPipelineState] = [:], screen: Screen?

    private struct Drawn { let corners: any MTLBuffer, indices: any MTLBuffer, count: Int }
    /// What lies in memory for the place we are in.
    private struct Here { let lamps: Bool, meshes: [Drawn], shapes: [Drawn], plants, clouds: any MTLBuffer, balls: Int, land, tracks: any MTLTexture, cracks, plates: (any MTLTexture)? }
    /// What one picture is drawn into before it is a picture.
    private struct Screen { let width, height: Int, color, depth: any MTLTexture }

    init() throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(), let library = device.makeDefaultLibrary() else { throw Trouble("There is no Metal here") }
        self.device = device; self.queue = queue; self.library = library
        func depth(_ write: Bool) throws -> any MTLDepthStencilState {
            let d = MTLDepthStencilDescriptor(); d.depthCompareFunction = .lessEqual; d.isDepthWriteEnabled = write
            guard let s = device.makeDepthStencilState(descriptor: d) else { throw Trouble("no depth state") }; return s
        }
        solid = try depth(true); behind = try depth(false)
        noise = try Self.texture(device, .r16Float, 256, 256, noisePicture().map { Float16($0) })
        func map(_ size: Int, _ name: String) throws -> any MTLTexture { try Self.empty(device, Self.depthFormat, size, size, [.renderTarget, .shaderRead], .private, name: name) }
        shade = try map(World.shadeSize, "shadow of the country"); own = try map(World.ownSize, "shadow of who lives there")
        func buffers(_ length: Int) throws -> [any MTLBuffer] { try (0...Self.atOnce).map { _ in guard let b = device.makeBuffer(length: length, options: .storageModeShared) else { throw Trouble("no memory") }; return b } }
        func kept(_ d: [UInt8]) throws -> any MTLBuffer { guard let b = d.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }) else { throw Trouble("no memory") }; return b }
        let pip = StandInBody.pip; body = (try kept(pip.still), try kept(pip.moving), try kept(pip.index), pip.indices, pip.corners)
        // One more than are on their way at once, for a picture that is drawn beside them, such as a portrait.
        told = try buffers(Self.wideAt + MemoryLayout<Frame>.stride); steps = try buffers(Tracks.n * Tracks.n * 2); moving = try buffers(Self.movingLength)
        scenes = try Scenes(device, library, Self.format, Self.depthFormat, atOnce: Self.atOnce + 1)
        creatures = try CreatureRenderer(device, library, Self.format, Self.depthFormat, atOnce: Self.atOnce + 1)
    }

    // Memory.

    private static func empty(_ device: any MTLDevice, _ format: MTLPixelFormat, _ w: Int, _ h: Int, _ usage: MTLTextureUsage, _ mode: MTLStorageMode, samples: Int = 1, mips: Bool = false, name: String) throws -> any MTLTexture {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: w, height: h, mipmapped: mips)
        d.usage = usage; d.storageMode = mode; if samples > 1 { d.textureType = .type2DMultisample; d.sampleCount = samples }
        guard let t = device.makeTexture(descriptor: d) else { throw Trouble("no texture for the \(name)") }
        t.label = name; return t
    }
    private static func texture<T>(_ device: any MTLDevice, _ format: MTLPixelFormat, _ w: Int, _ h: Int, _ data: [T], mips: Bool = false, name: String = "data") throws -> any MTLTexture {
        let t = try empty(device, format, w, h, .shaderRead, .shared, mips: mips, name: name)
        data.withUnsafeBytes { t.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: $0.baseAddress!, bytesPerRow: $0.count / h) }
        return t
    }
    private func buffer<T>(_ data: [T]) throws -> any MTLBuffer {
        guard let b = data.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }) else { throw Trouble("no memory") }
        return b
    }

    /// Goes to a place. What was there before is let go as soon as no picture needs it.
    func go(to load: Load) throws {
        let p = load.place, n = p.land.n, size = Crust.texels
        let cracks = load.cracks.isEmpty ? nil : try Self.texture(device, .rg8Unorm, size, size, load.cracks, mips: true, name: "cracks")
        if let cracks, let c = queue.makeCommandBuffer(), let b = c.makeBlitCommandEncoder() { b.generateMipmaps(for: cracks); b.endEncoding(); c.commit() }
        guard let plants = device.makeBuffer(length: max(1, p.planting.capacity) * MemoryLayout<F4>.stride, options: .storageModeShared) else { throw Trouble("no memory for plants") }
        try scenes.go(to: p); let high = World.shadeSize + (p.setting?.far == nil ? 0 : World.farSize); if shade.height != high { shade = try Self.empty(device, Self.depthFormat, World.shadeSize, high, [.renderTarget, .shaderRead], .private, name: "shadow of the country") }
        here = Here(lamps: p.lamps,
            meshes: try p.meshes.map { Drawn(corners: try buffer($0.vertices), indices: try buffer($0.indices), count: $0.indices.count) },
            shapes: try p.shapes.map { Drawn(corners: try buffer($0.corners), indices: try buffer($0.indices), count: $0.indices.count) },
            plants: plants, clouds: try buffer(p.clouds.flatMap { [$0.0, $0.1] }), balls: p.clouds.count,
            land: try Self.texture(device, .rgba16Float, n, n, load.land, name: "land"), tracks: try Self.texture(device, .rg8Unorm, Tracks.n, Tracks.n, p.tracks.bytes, name: "tracks"),
            cracks: cracks, plates: load.plates.isEmpty ? nil : try Self.texture(device, .rgba32Float, Crust.n, Crust.n, load.plates, name: "plates"))
    }

    private func screen(_ w: Int, _ h: Int) throws -> Screen {
        if let s = screen, s.width == w, s.height == h { return s }
        #if targetEnvironment(simulator)
        let mode = MTLStorageMode.private // it knows no memoryless
        #else
        let mode = MTLStorageMode.memoryless
        #endif
        let s = Screen(width: w, height: h, color: try Self.empty(device, Self.format, w, h, .renderTarget, mode, samples: Self.samples, name: "samples of color"),
            depth: try Self.empty(device, Self.depthFormat, w, h, .renderTarget, mode, samples: Self.samples, name: "samples of depth"))
        screen = s; return s
    }

    // Pipelines. Each is made once, when it is first needed.

    private func look(_ corner: String, _ color: String?, samples: Int = 1, lamps: Bool = false, coverage: Bool = false) throws -> any MTLRenderPipelineState {
        let name = "\(corner) \(color ?? "") \(samples) \(lamps)"; if let p = looks[name] { return p }
        let values = MTLFunctionConstantValues(); var on = lamps; values.setConstantValue(&on, type: .bool, index: 0)
        let d = MTLRenderPipelineDescriptor(); d.label = name
        d.vertexFunction = try library.makeFunction(name: corner, constantValues: values); d.depthAttachmentPixelFormat = Self.depthFormat; d.rasterSampleCount = samples
        if let color { d.fragmentFunction = try library.makeFunction(name: color, constantValues: values); d.colorAttachments[0].pixelFormat = Self.format; d.isAlphaToCoverageEnabled = coverage }
        let p = try device.makeRenderPipelineState(descriptor: d); looks[name] = p; return p
    }
    private func look(_ s: Surface, _ lamps: Bool, _ samples: Int) throws -> any MTLRenderPipelineState {
        let (corner, color) = switch s {
        case .windGround: ("land_corner", "wind_ground")
        case .ridge: ("land_corner", "ridge")
        case .paper: ("paper_corner", "paper")
        case .crown: ("crown_corner", "crown")
        case .water: ("land_corner", "water")
        case .ball: ("ball_corner", "ball")
        case .prop: ("prop_corner", "paper")
        case .body: ("body_corner", "body")
        case .cloth: ("cloth_corner", "cloth")
        case .seeds: ("seed_corner", "seed")
        case .birds: ("bird_corner", "bird")
        case .grass: ("grass_corner", "grass")
        case .sky: ("sky_corner", "sky")
        case .clouds: ("cloud_corner", "cloud")
        }
        return try look(corner, color, samples: samples, lamps: lamps, coverage: s == .clouds)
    }

    // A picture.

    /// Everything for one picture, into `to`. things: who is there, and what belongs to them.
    func draw(_ p: Picture, _ things: [CreatureRenderer.Thing] = [], to: any MTLTexture, clear: Bool = false) throws -> any MTLCommandBuffer {
        guard let here else { throw Trouble("nowhere") }
        guard let commands = queue.makeCommandBuffer() else { throw Trouble("no command buffer") }
        let s = try screen(to.width, to.height)
        turn = (turn + 1) % told.count; let frame = told[turn]
        withUnsafeBytes(of: p.frame) { frame.contents().copyMemory(from: $0.baseAddress!, byteCount: $0.count) }
        if p.frame.far_shade.z > 0 { var wide = p.frame; wide.to_shade = wide.to_far; withUnsafeBytes(of: wide) { frame.contents().advanced(by: Self.wideAt).copyMemory(from: $0.baseAddress!, byteCount: $0.count) } }
        func move<T>(_ l: [T], to at: Int, most: Int) { l.withUnsafeBytes { moving[turn].contents().advanced(by: at).copyMemory(from: $0.baseAddress ?? UnsafeRawPointer(bitPattern: 16)!, byteCount: min(most, $0.count)) } }
        move(p.cloth, to: 0, most: Self.seedsAt); move(p.seeds, to: Self.seedsAt, most: Self.birdsAt - Self.seedsAt); move(p.birds, to: Self.birdsAt, most: Self.movingLength - Self.birdsAt)
        for f in p.fresh { f.plants.withUnsafeBytes { here.plants.contents().advanced(by: f.start * MemoryLayout<F4>.stride).copyMemory(from: $0.baseAddress!, byteCount: $0.count) } }
        if let t = p.tracks, let blit = commands.makeBlitCommandEncoder() {
            t.bytes.withUnsafeBytes { steps[turn].contents().copyMemory(from: $0.baseAddress!, byteCount: $0.count) }
            blit.copy(from: steps[turn], sourceOffset: 0, sourceBytesPerRow: t.width * 2, sourceBytesPerImage: t.width * t.height * 2, sourceSize: MTLSizeMake(t.width, t.height, 1),
                to: here.tracks, destinationSlice: 0, destinationLevel: 0, destinationOrigin: MTLOriginMake(t.x, t.y, 0))
            blit.endEncoding()
        }
        try scenes.take(p, turn: turn)
        try creatures.take(things, turn: turn)
        if p.shade { try cast(p, .still, into: shade, here, frame, commands) }
        try cast(p, .living, into: own, here, frame, commands)
        if let (e, other, at) = try scenes.outline(commands) { // the same shadow, as if we were the sun: whoever lives here, and nothing they have
            defer { e.endEncoding() }; e.setVertexBuffer(other, offset: at, index: 1); try creatures.cast(e); if p.items.contains(where: { $0.surface == .body }) { e.setRenderPipelineState(try look("body_shadow", nil)); drawBody(e) }
        }
        if let (e, mirrored, at) = try scenes.mirror(commands, p, width: to.width, height: to.height) { // whoever moves is in it, and what the country says
            defer { e.endEncoding() }; try fill(e, p, p.items.filter { $0.shadow == .living }, here, mirrored, at, samples: 1); try scenes.paint(e, samples: 1, mirrored: true)
        }
        try paint(p, into: to, s, here, frame, commands, clear: clear)
        return commands
    }

    private func cast(_ p: Picture, _ who: Item.Shadow, into map: any MTLTexture, _ here: Here, _ frame: any MTLBuffer, _ commands: any MTLCommandBuffer) throws {
        let d = MTLRenderPassDescriptor(), a = d.depthAttachment!; a.texture = map; a.loadAction = .clear; a.clearDepth = 1; a.storeAction = .store
        guard let e = commands.makeRenderCommandEncoder(descriptor: d) else { throw Trouble("no shadow pass") }
        defer { e.endEncoding() }
        e.label = map.label; e.setDepthStencilState(solid); e.setCullMode(.none)
        let size = World.shadeSize, wide = World.farSize, parts = who == .still && p.frame.far_shade.z > 0 ? [(0, 0, size), (Self.wideAt, size, wide)] : [(0, 0, map.width)]
        for (at, y, n) in parts {
            if parts.count > 1 { e.setViewport(MTLViewport(originX: 0, originY: Double(y), width: Double(n), height: Double(n), znear: 0, zfar: 1)); e.setScissorRect(MTLScissorRect(x: 0, y: y, width: n, height: n)) }
            e.setVertexBuffer(frame, offset: at, index: 1); try throwing(p, who, here, e)
        }
    }
    /// All that throws a shadow of this kind.
    private func throwing(_ p: Picture, _ who: Item.Shadow, _ here: Here, _ e: any MTLRenderCommandEncoder) throws {
        try scenes.cast(who, e)
        if who == .living { try creatures.cast(e) }
        for item in p.items where item.shadow == who {
            if item.surface == .body { e.setRenderPipelineState(try look("body_shadow", nil)); drawBody(e); continue }
            guard let m = item.mesh.map({ here.meshes[$0] }) else { continue }
            var slot = UInt32(item.slot); e.setVertexBytes(&slot, length: 4, index: 3)
            e.setRenderPipelineState(try look(item.surface == .ball || item.surface == .prop ? "prop_shadow" : item.surface == .crown ? "crown_shadow" : "paper_shadow", nil))
            e.setVertexBuffer(m.corners, offset: 0, index: 0); e.drawIndexedPrimitives(type: .triangle, indexCount: m.count, indexType: .uint32, indexBuffer: m.indices, indexBufferOffset: 0)
        }
    }

    private func drawBody(_ e: any MTLRenderCommandEncoder) {
        var many = UInt32(body.many); e.setVertexBytes(&many, length: 4, index: 3); e.setVertexBuffer(body.skin, offset: 0, index: 0); e.setVertexBuffer(body.poses, offset: 0, index: 2)
        e.drawIndexedPrimitives(type: .triangle, indexCount: body.count, indexType: .uint16, indexBuffer: body.indices, indexBufferOffset: 0)
    }

    private func paint(_ p: Picture, into to: any MTLTexture, _ s: Screen, _ here: Here, _ frame: any MTLBuffer, _ commands: any MTLCommandBuffer, clear: Bool) throws {
        let d = MTLRenderPassDescriptor(), c = d.colorAttachments[0]!, z = d.depthAttachment!
        c.clearColor = MTLClearColorMake(0, 0, 0, clear ? 0 : 1)
        c.texture = s.color; c.resolveTexture = to; c.loadAction = .clear; c.storeAction = .multisampleResolve
        z.texture = s.depth; z.loadAction = .clear; z.clearDepth = 1; z.storeAction = .dontCare
        guard let e = commands.makeRenderCommandEncoder(descriptor: d) else { throw Trouble("no pass for the picture") }
        defer { e.endEncoding() }
        e.label = "picture"; try fill(e, p, p.items, here, frame, 0, samples: Self.samples)
        if let (other, at) = scenes.other { bind(e, here, other, at); e.setDepthStencilState(solid); e.setRenderPipelineState(try look(.body, here.lamps, Self.samples)); e.setCullMode(.none); drawBody(e); bind(e, here, frame, 0) } // somebody of stone
        try scenes.paint(e, samples: Self.samples)
        bind(e, here, frame, 0); e.setDepthStencilState(solid); try creatures.paintClear(e, samples: Self.samples, lamps: here.lamps)
    }
    /// What every shader looks at.
    private func bind(_ e: any MTLRenderCommandEncoder, _ here: Here, _ frame: any MTLBuffer, _ at: Int) {
        e.setFrontFacing(.counterClockwise); e.setVertexBuffer(frame, offset: at, index: 1); e.setFragmentBuffer(frame, offset: at, index: 1)
        for (i, t) in [noise, here.land, here.tracks].enumerated() { e.setVertexTexture(t, index: i); e.setFragmentTexture(t, index: i) }
        for (i, t) in ([shade, own, here.cracks, here.plates] as [(any MTLTexture)?]).enumerated() where t != nil { e.setFragmentTexture(t, index: i + 3) }
    }
    /// Draws these things, as they are seen in the frame that lies there.
    private func fill(_ e: any MTLRenderCommandEncoder, _ p: Picture, _ items: [Item], _ here: Here, _ frame: any MTLBuffer, _ at: Int, samples: Int) throws {
        bind(e, here, frame, at); e.setDepthStencilState(solid); try creatures.paint(e, samples: samples, lamps: here.lamps)
        for item in items {
            e.setRenderPipelineState(try look(item.surface, here.lamps, samples)); e.setDepthStencilState(item.surface == .sky ? behind : solid)
            switch item.surface {
            case .sky:
                e.setCullMode(.none); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            case .clouds:
                e.setCullMode(.none); e.setVertexBuffer(here.clouds, offset: 0, index: 2); e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: here.balls)
            case .grass:
                e.setCullMode(.none); e.setVertexBuffer(here.plants, offset: 0, index: 2); var shape = -1
                for r in p.plants {
                    let m = here.shapes[r.shape]
                    if r.shape != shape { shape = r.shape; e.setVertexBuffer(m.corners, offset: 0, index: 0) }
                    var first = UInt32(r.start); e.setVertexBytes(&first, length: 4, index: 3)
                    e.drawIndexedPrimitives(type: .triangle, indexCount: m.count, indexType: .uint32, indexBuffer: m.indices, indexBufferOffset: 0, instanceCount: r.count)
                }
            case .body:
                e.setCullMode(.none); drawBody(e)
            case .cloth, .seeds, .birds:
                guard let m = item.mesh.map({ here.meshes[$0] }) else { continue }
                e.setCullMode(.none); e.setVertexBuffer(item.surface == .cloth ? moving[turn] : m.corners, offset: 0, index: 0); if item.surface != .cloth { e.setVertexBuffer(moving[turn], offset: item.surface == .seeds ? Self.seedsAt : Self.birdsAt, index: 2) }
                e.drawIndexedPrimitives(type: .triangle, indexCount: m.count, indexType: .uint32, indexBuffer: m.indices, indexBufferOffset: 0, instanceCount: item.surface == .cloth ? 1 : item.surface == .seeds ? p.seeds.count : p.birds.count / 3)
            default:
                var slot = UInt32(item.slot); e.setVertexBytes(&slot, length: 4, index: 3)
                guard let m = item.mesh.map({ here.meshes[$0] }) else { continue }
                e.setCullMode(item.surface == .ridge ? .none : .back); e.setVertexBuffer(m.corners, offset: 0, index: 0)
                e.drawIndexedPrimitives(type: .triangle, indexCount: m.count, indexType: .uint32, indexBuffer: m.indices, indexBufferOffset: 0)
            }
        }
    }

    /// One picture as an image. Waits until it is done. clear: where nothing is drawn one sees through.
    func image(_ p: Picture, _ things: [CreatureRenderer.Thing] = [], width w: Int, height h: Int, clear: Bool = false) throws -> CGImage {
        let to = try Self.empty(device, Self.format, w, h, .renderTarget, .private, name: "image"), row = w * 4
        let commands = try draw(p, things, to: to, clear: clear)
        guard let out = device.makeBuffer(length: row * h, options: .storageModeShared), let blit = commands.makeBlitCommandEncoder() else { throw Trouble("no memory for an image") }
        blit.copy(from: to, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOriginMake(0, 0, 0), sourceSize: MTLSizeMake(w, h, 1), to: out, destinationOffset: 0, destinationBytesPerRow: row, destinationBytesPerImage: row * h)
        blit.endEncoding(); commands.commit(); commands.waitUntilCompleted()
        if let e = commands.error { throw e }
        let data = Data(bytes: out.contents(), count: row * h) as CFData
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let from = CGDataProvider(data: data),
              let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: row, space: space, bitmapInfo: CGBitmapInfo(rawValue: CGBitmapInfo.byteOrder32Little.rawValue | (clear ? CGImageAlphaInfo.premultipliedFirst : .noneSkipFirst).rawValue),
                                  provider: from, decode: nil, shouldInterpolate: false, intent: .defaultIntent) else { throw Trouble("no image") }
        return image
    }
}
