// Draws what a country has of its own: the pieces of its `Setting`, each with the functions it names. Renderer.swift opens the passes and binds what every
// surface needs (the frame, noise, land, tracks, shadows); this adds the rest, and knows of no country.
import Metal
import MorrowCore

@MainActor final class Scenes {
    private let device: any MTLDevice, library: any MTLLibrary, format, depthFormat: MTLPixelFormat
    private var here: Here?, looks: [Look: any MTLRenderPipelineState] = [:], screen: (color: any MTLTexture, depth: any MTLTexture)?, sheet, shape: (any MTLTexture)?
    /// What is different in every picture, one for each that is on its way: what the shaders are told, the lists, and the frame for the mirror.
    private var moving: [(any MTLBuffer)?], now: Now?
    private let solid, clear: any MTLDepthStencilState
    #if targetEnvironment(simulator)
    private static let passing = MTLStorageMode.private // it knows no memoryless
    #else
    private static let passing = MTLStorageMode.memoryless
    #endif

    private struct Drawn { let corners, indices: any MTLBuffer, count: Int }
    private struct Kind { let shapes: [Drawn], plants: any MTLBuffer }
    private struct Here { let pieces: [Piece], meshes: [Drawn], kinds: [Kind], lamps: Bool, always: [(buffer: any MTLBuffer, rows: Int)], chart: (any MTLTexture)? }
    /// Where in `moving` what lies for this picture.
    private struct Now { let buffer: any MTLBuffer, told: Int, lists: [(at: Int, rows: Int)], mirror: Int, other, outline: Int?, plants: [[Planting.Range]], hides: Set<String> }
    private struct Look: Hashable { let corner: String, color: String?, samples: Int, lamps, clear, soft: Bool }

    /// It draws what has come there and the weather, and not the country.
    private let guests: Bool

    init(_ device: any MTLDevice, _ library: any MTLLibrary, _ format: MTLPixelFormat, _ depthFormat: MTLPixelFormat, atOnce: Int, guests: Bool = false) throws {
        self.guests = guests
        self.device = device; self.library = library; self.format = format; self.depthFormat = depthFormat; moving = Array(repeating: nil, count: atOnce)
        func depth(_ write: Bool) throws -> any MTLDepthStencilState {
            let d = MTLDepthStencilDescriptor(); d.depthCompareFunction = .lessEqual; d.isDepthWriteEnabled = write
            guard let s = device.makeDepthStencilState(descriptor: d) else { throw Renderer.Trouble("no depth state") }; return s
        }
        solid = try depth(true); clear = try depth(false)
    }

    // Memory.

    private func buffer<T>(_ data: [T]) throws -> any MTLBuffer {
        guard let b = data.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }) else { throw Renderer.Trouble("no memory for a setting") }; return b
    }
    func go(to p: Place) throws {
        here = nil; now = nil; sheet = nil; guard let s = guests ? p.there() : p.setting else { return }
        if s.sheet { let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: Sheet.n, height: Sheet.n, mipmapped: true); d.usage = .shaderRead; d.storageMode = .private; sheet = device.makeTexture(descriptor: d); sheet?.label = "lines on the ground" }
        func drawn<T>(_ c: [T], _ i: [UInt32]) throws -> Drawn { Drawn(corners: try buffer(c), indices: try buffer(i), count: i.count) }
        here = Here(pieces: s.pieces, meshes: try s.meshes.map { try drawn($0.vertices, $0.indices) }, kinds: try s.growths.map { g in
            guard let b = device.makeBuffer(length: max(1, g.capacity) * MemoryLayout<F4>.stride, options: .storageModeShared) else { throw Renderer.Trouble("no memory for plants") }
            return Kind(shapes: try g.shapes.map { try drawn($0.corners, $0.indices) }, plants: b)
        }, lamps: p.lamps, always: try s.always.map { (try buffer($0), $0.count) }, chart: try s.chart.map { c in
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: c.size, height: c.size, mipmapped: true); d.mipmapLevelCount = c.levels.count; d.usage = .shaderRead; d.storageMode = .shared
            guard let t = device.makeTexture(descriptor: d) else { throw Renderer.Trouble("no texture for a setting") }; t.label = "its own"
            for (i, l) in c.levels.enumerated() { let n = max(1, c.size >> i); l.withUnsafeBytes { t.replace(region: MTLRegionMake2D(0, 0, n, n), mipmapLevel: i, withBytes: $0.baseAddress!, bytesPerRow: n * 8) } }; return t
        })
    }
    /// A pass for the outline of whoever lives here, and the frame for it. Nil if nobody asks for it.
    func outline(_ commands: any MTLCommandBuffer) throws -> (any MTLRenderCommandEncoder, frame: any MTLBuffer, at: Int)? {
        guard let now, let at = now.outline else { return nil }
        if shape == nil {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: depthFormat, width: 1024, height: 1024, mipmapped: false); d.usage = [.renderTarget, .shaderRead]; d.storageMode = .private
            shape = device.makeTexture(descriptor: d); shape?.label = "outline"
        }
        let d = MTLRenderPassDescriptor(), a = d.depthAttachment!; a.texture = shape; a.loadAction = .clear; a.clearDepth = 1; a.storeAction = .store
        guard shape != nil, let e = commands.makeRenderCommandEncoder(descriptor: d) else { throw Renderer.Trouble("no pass for the outline") }
        e.label = "outline"; e.setDepthStencilState(solid); e.setCullMode(.none); return (e, now.buffer, at)
    }
    /// The frame with somebody in it who is only of stone.
    var other: (any MTLBuffer, Int)? { now.flatMap { n in n.other.map { (n.buffer, $0) } } }
    /// Puts everything for one picture where the graphics card can read it. turn: which of those that are on their way at once.
    func take(_ p: Picture, turn: Int, _ commands: any MTLCommandBuffer) throws {
        now = nil; guard let here, let d = guests ? p.guests : p.setting else { return }
        if let sheet, !d.sheet.isEmpty, let all = device.makeBuffer(length: d.sheet.reduce(0) { $0 + $1.bytes.count }, options: .storageModeShared), let blit = commands.makeBlitCommandEncoder() {
            var at = 0; for q in d.sheet { // new lines on the ground, in each of its sizes
                q.bytes.withUnsafeBytes { all.contents().advanced(by: at).copyMemory(from: $0.baseAddress!, byteCount: $0.count) }
                blit.copy(from: all, sourceOffset: at, sourceBytesPerRow: q.width, sourceBytesPerImage: q.bytes.count, sourceSize: MTLSizeMake(q.width, q.height, 1), to: sheet, destinationSlice: 0, destinationLevel: q.level, destinationOrigin: MTLOriginMake(q.x, q.y, 0)); at += q.bytes.count
            }
            blit.endEncoding()
        }
        for (k, fresh) in zip(here.kinds, d.fresh) { for f in fresh { f.plants.withUnsafeBytes { k.plants.contents().advanced(by: f.start * MemoryLayout<F4>.stride).copyMemory(from: $0.baseAddress!, byteCount: $0.count) } } }
        var end = 0; func room(_ bytes: Int) -> Int { defer { end += (bytes + 255) & ~255 }; return end } // the simulator wants steps of 256
        let row = MemoryLayout<F4>.stride, told = room(d.told.count * row), lists = d.lists.map { (at: room($0.count * row), rows: $0.count) }, mirror = room(MemoryLayout<Frame>.stride), other = d.other.map { _ in room(MemoryLayout<Frame>.stride) }, outline = d.outline.map { _ in room(MemoryLayout<Frame>.stride) }
        if (moving[turn]?.length ?? 0) < end { moving[turn] = device.makeBuffer(length: end * 2, options: .storageModeShared) }
        guard let b = moving[turn] else { throw Renderer.Trouble("no memory for what moves") }
        func put(_ l: [F4], _ at: Int) { if !l.isEmpty { l.withUnsafeBytes { b.contents().advanced(by: at).copyMemory(from: $0.baseAddress!, byteCount: $0.count) } } }
        put(d.told, told); for (l, w) in zip(d.lists, lists) { put(l, w.at) }
        if let m = d.mirror { withUnsafeBytes(of: m) { b.contents().advanced(by: mirror).copyMemory(from: $0.baseAddress!, byteCount: $0.count) } }
        for (o, at) in [(d.other, other), (d.outline, outline)] { if let o, let at { withUnsafeBytes(of: o) { b.contents().advanced(by: at).copyMemory(from: $0.baseAddress!, byteCount: $0.count) } } }
        now = Now(buffer: b, told: told, lists: lists, mirror: mirror, other: other, outline: outline, plants: d.plants, hides: d.hides)
    }

    // The mirror: the same picture from below the water, of what stands in it, at less than half its size and with one sample.

    /// A pass for it, with its own frame where the picture's would be. Nil if nothing mirrors here.
    func mirror(_ commands: any MTLCommandBuffer, _ p: Picture, width: Int, height: Int) throws -> (any MTLRenderCommandEncoder, frame: any MTLBuffer, at: Int)? {
        guard let now, p.setting?.mirror != nil else { return nil }
        let w = Int((Double(width) * 0.42).rounded()), h = Int((Double(height) * 0.42).rounded())
        if screen?.color.width != w || screen?.color.height != h {
            func texture(_ f: MTLPixelFormat, _ usage: MTLTextureUsage, _ mode: MTLStorageMode, _ name: String) throws -> any MTLTexture {
                let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: w, height: h, mipmapped: false); d.usage = usage; d.storageMode = mode
                guard let t = device.makeTexture(descriptor: d) else { throw Renderer.Trouble("no texture for the \(name)") }; t.label = name; return t
            }
            screen = (try texture(format, [.renderTarget, .shaderRead], .private, "mirror"), try texture(depthFormat, .renderTarget, Self.passing, "depth of the mirror"))
        }
        let d = MTLRenderPassDescriptor(), c = d.colorAttachments[0]!, z = d.depthAttachment!
        c.texture = screen!.color; c.loadAction = .clear; c.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0); c.storeAction = .store; z.texture = screen!.depth; z.loadAction = .clear; z.clearDepth = 1; z.storeAction = .dontCare
        guard let e = commands.makeRenderCommandEncoder(descriptor: d) else { throw Renderer.Trouble("no pass for the mirror") }
        e.label = "mirror"; return (e, now.buffer, now.mirror)
    }

    // Drawing.

    private func look(_ corner: String, _ color: String?, samples: Int, lamps: Bool, clear: Bool, soft: Bool = false) throws -> any MTLRenderPipelineState {
        let k = Look(corner: corner, color: color, samples: samples, lamps: lamps, clear: clear, soft: soft); if let p = looks[k] { return p }
        let values = MTLFunctionConstantValues(); var on = lamps; values.setConstantValue(&on, type: .bool, index: 0)
        let d = MTLRenderPipelineDescriptor(); d.label = corner + " " + (color ?? ""); d.vertexFunction = try library.makeFunction(name: corner, constantValues: values); d.depthAttachmentPixelFormat = depthFormat; d.rasterSampleCount = samples; d.isAlphaToCoverageEnabled = soft
        if let color {
            d.fragmentFunction = try library.makeFunction(name: color, constantValues: values); let c = d.colorAttachments[0]!; c.pixelFormat = format
            if clear { c.isBlendingEnabled = true; c.sourceRGBBlendFactor = .sourceAlpha; c.destinationRGBBlendFactor = .oneMinusSourceAlpha; c.sourceAlphaBlendFactor = .one; c.destinationAlphaBlendFactor = .oneMinusSourceAlpha }
        }
        let p = try device.makeRenderPipelineState(descriptor: d); looks[k] = p; return p
    }
    /// Shadows of those pieces that throw one of this kind. The frame is bound already.
    func cast(_ who: Item.Shadow, _ e: any MTLRenderCommandEncoder) throws {
        guard let here, let now else { return }
        for p in here.pieces where p.shadow == who { if let s = p.way.shadow { e.setRenderPipelineState(try look(s, nil, samples: 1, lamps: false, clear: false)); draw(p, here, now, e) } }
    }
    /// All pieces, the clear ones last. What every surface needs is bound already. Call it after everything else that is solid.
    func paint(_ e: any MTLRenderCommandEncoder, samples: Int, mirrored: Bool = false) throws {
        guard let here, let now else { return }
        e.setVertexBuffer(now.buffer, offset: now.told, index: 4); e.setFragmentBuffer(now.buffer, offset: now.told, index: 4); if !mirrored, let screen { e.setFragmentTexture(screen.color, index: 7) }; if let sheet { e.setFragmentTexture(sheet, index: 8) }
        if let c = here.chart { e.setVertexTexture(c, index: 10); e.setFragmentTexture(c, index: 10) }; if let shape { e.setFragmentTexture(shape, index: 9) }
        for last in [false, true] {
            e.setDepthStencilState(last ? clear : solid)
            for p in here.pieces where p.way.clear == last && (!mirrored || p.mirrored) && !now.hides.contains(p.way.color) {
                e.setRenderPipelineState(try look(p.way.corner, p.way.color, samples: samples, lamps: here.lamps, clear: last, soft: p.way.soft)); e.setCullMode(p.way.both ? .none : .back); draw(p, here, now, e, nearest: mirrored)
            }
        }
    }
    private func draw(_ p: Piece, _ here: Here, _ now: Now, _ e: any MTLRenderCommandEncoder, nearest: Bool = false) {
        func draw(_ d: Drawn, _ many: Int) { e.drawIndexedPrimitives(type: .triangle, indexCount: d.count, indexType: .uint32, indexBuffer: d.indices, indexBufferOffset: 0, instanceCount: many) }
        switch p.of {
        case .mesh(let i): let m = here.meshes[i]; e.setVertexBuffer(m.corners, offset: 0, index: 0); draw(m, 1)
        case .each(let i, let list, let rows):
            let m = here.meshes[i], l = now.lists[list]; guard l.rows >= rows else { return }
            e.setVertexBuffer(m.corners, offset: 0, index: 0); e.setVertexBuffer(now.buffer, offset: l.at, index: 2); draw(m, l.rows / rows)
        case .always(let i, let list, let rows):
            let m = here.meshes[i], l = here.always[list]; e.setVertexBuffer(m.corners, offset: 0, index: 0); e.setVertexBuffer(l.buffer, offset: 0, index: 2); draw(m, l.rows / rows)
        case .plants(let i):
            let k = here.kinds[i]; e.setVertexBuffer(k.plants, offset: 0, index: 2); var shape = -1
            for r in now.plants[i] where !nearest || r.shape == 0 {
                let m = k.shapes[r.shape]; if r.shape != shape { shape = r.shape; e.setVertexBuffer(m.corners, offset: 0, index: 0) }
                var first = UInt32(r.start); e.setVertexBytes(&first, length: 4, index: 3); draw(m, r.count)
            }
        }
    }
}
