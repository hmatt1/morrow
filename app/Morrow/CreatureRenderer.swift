// Draws whoever lives there, and what belongs to them: eggs and their shells, the flowers of a goodbye. The shaders are in Creature.metal. Passes
// and the country belong to `Renderer`, which calls this four times for a picture:
//
//     try creatures.take(things, turn: turn)           what they are like now goes into memory
//     try creatures.cast(e)                            their shadows, in the pass of the small shadow map
//     try creatures.paint(e, samples: 4, lamps: on)    they themselves, in the pass of the picture, anywhere before its end
//     try creatures.paintClear(e, samples: 4, lamps: on)   and last of all what of them is seen through
//
// The frame has to lie at 1, and noise and both shadow maps at the textures 0, 3 and 4, as for everything else.
//
// A body is put into memory once (`body(of:)`). Growing it takes some hundredths of a second, so do that beside the main thread:
//     let grown = await Task.detached { Grown(likeness, detail: CreatureRenderer.detail(company: n)) }.value
import Metal
import MorrowBeasts
import struct MorrowBeasts.Seen // the core has one of its own
import MorrowCore

/// What of somebody is different in every picture, as the shaders take it.
struct Sight: Sendable {
    var bones: [Rows] = [], hair: [Seen.Place] = [], webs: [Seen.Place] = [], clearWebs: [Seen.Place] = [], eyes: [EyeNow] = [], puffs: [SIMD4<Float>] = [], skin: SkinRows
    init(_ s: Seen, _ look: Look) { bones = s.bones; hair = s.hair; webs = s.webs; clearWebs = s.clearWebs; eyes = s.eyes; puffs = s.puffs; skin = SkinRows(look, s.skin) }
    init(skin: SkinRows) { self.skin = skin }
    /// The middle of all that is to be seen of it, and how far it reaches from there: for a picture that is to hold all of it. Takes a thousandth of a second.
    func box(_ g: Grown) -> (middle: SIMD3<Double>, reach: Double) {
        var p: [SIMD3<Float>] = (hair + webs + clearWebs).map { SIMD3($0.x, $0.y, $0.z) }
        for c in g.solid.corners + (g.clear?.corners ?? []) { let r = SIMD4<Float>(c.x, c.y, c.z, 1); var o = SIMD3<Float>.zero; for i in 0..<4 where c.weights[i] > 0 { let b = bones[Int(c.bones[i])]; o += SIMD3((b.x * r).sum(), (b.y * r).sum(), (b.z * r).sum()) * c.weights[i] }; p.append(o) }
        guard var lo = p.first else { return (.zero, 1) }; var hi = lo; for q in p { lo = pointwiseMin(lo, q); hi = pointwiseMax(hi, q) }
        let m = (lo + hi) / 2; return (SIMD3<Double>(m), Double(p.reduce(0) { max($0, (($1 - m) * ($1 - m)).sum()) }.squareRoot()))
    }
    /// Something is to be seen on its skin. Whoever is well has a shorter shader.
    var feels: Bool { let a = skin.fade_green_cold_sneeze, b = skin.ribs_torn_sore_leg; return max(a.max(), b.x, b.y, b.z) > 0.01 }
}

@MainActor final class CreatureRenderer {
    struct Trouble: Error, CustomStringConvertible { let description: String; init(_ d: String) { description = d } }

    /// A list of corners and how they make triangles, in memory.
    final class Shape {
        let corners: any MTLBuffer, indices: any MTLBuffer, count: Int
        init(corners: any MTLBuffer, indices: any MTLBuffer, count: Int) { self.corners = corners; self.indices = indices; self.count = count }
    }
    /// Somebody's body, in memory.
    final class Body {
        let look: Look, few: Bool
        fileprivate let solid: Shape, clear: Shape?, hair: Shape?, webs: Shape?, clearWebs: Shape?, pieces: any MTLBuffer, eyes: (any MTLBuffer)?
        fileprivate init(_ g: Grown, few: Bool, solid: Shape, clear: Shape?, hair: Shape?, webs: Shape?, clearWebs: Shape?, pieces: any MTLBuffer, eyes: (any MTLBuffer)?) {
            look = g.look; self.few = few; self.solid = solid; self.clear = clear; self.hair = hair; self.webs = webs; self.clearWebs = clearWebs; self.pieces = pieces; self.eyes = eyes
        }
    }
    /// What can be drawn here.
    enum Thing {
        case somebody(Body, Sight)
        /// The same, but only of stone, in the two tones of the frame (`statue`). It throws no shadow, and is drawn by a call of its own.
        case stone(Body, Sight)
        /// An egg, or a piece of its shell.
        case shell(Shape, EggRows)
        case flowers(Shape)
    }

    /// So many at most are drawn with all their triangles; with more, each has about a third of them.
    nonisolated static func detail(company n: Int) -> Double { n > 1 ? 0.5 : 1 }

    /// How much snow lies in this country, 0 to 1.
    var white: Float = 0

    private let device: any MTLDevice, library: any MTLLibrary, format: MTLPixelFormat, depthFormat: MTLPixelFormat
    private let dome: Shape, lowDome: Shape
    private var looks: [String: any MTLRenderPipelineState] = [:]
    /// One for each picture on its way, and as long as it has to be.
    private var moving: [(any MTLBuffer)?], now: [Drawn] = [], turn = 0

    /// Where in `moving` everything about one of them lies.
    private struct Drawn { let thing: Thing; var at = Places() }
    private struct Places { var bones = 0, hair = 0, webs = 0, clearWebs = 0, eyes = 0, puffs = 0, skin = 0 }

    init(_ device: any MTLDevice, _ library: any MTLLibrary, _ format: MTLPixelFormat, _ depthFormat: MTLPixelFormat, atOnce: Int) throws {
        self.device = device; self.library = library; self.format = format; self.depthFormat = depthFormat; moving = Array(repeating: nil, count: atOnce)
        dome = try Self.shape(device, EyeDome.corners(few: false), EyeDome.indices(few: false)); lowDome = try Self.shape(device, EyeDome.corners(few: true), EyeDome.indices(few: true))
        // As the shaders read them. If one of these has changed in Beasts, nothing would be where it is looked for.
        let sizes = [(MemoryLayout<Corner>.stride, 64), (MemoryLayout<Rows>.stride, 48), (MemoryLayout<PieceRows>.stride, 80), (MemoryLayout<SkinRows>.stride, 192), (MemoryLayout<Ribbons.Corner>.stride, 12), (MemoryLayout<Seen.Place>.stride, 24), (MemoryLayout<EyeLook>.stride, 64), (MemoryLayout<EyeNow>.stride, 96), (MemoryLayout<ShellCorner>.stride, 32), (MemoryLayout<EggRows>.stride, 272), (MemoryLayout<FlowerCorner>.stride, 52)]
        if let wrong = sizes.firstIndex(where: { $0.0 != $0.1 }) { throw Trouble("the \(wrong + 1)th struct has \(sizes[wrong].0) bytes and not \(sizes[wrong].1)") }
    }

    // Memory.

    private static func buffer<T>(_ device: any MTLDevice, _ list: [T]) throws -> any MTLBuffer {
        guard let b = list.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }) else { throw Trouble("no memory") }
        return b
    }
    private static func shape<T>(_ device: any MTLDevice, _ corners: [T], _ indices: [UInt32]) throws -> Shape { Shape(corners: try buffer(device, corners), indices: try buffer(device, indices), count: indices.count) }

    func body(of g: Grown, few: Bool = false) throws -> Body {
        func ribbons(_ r: Ribbons) throws -> Shape? { r.indices.isEmpty ? nil : try Self.shape(device, r.corners, r.indices) }
        return Body(g, few: few, solid: try Self.shape(device, g.solid.corners, g.solid.indices), clear: try g.clear.map { try Self.shape(device, $0.corners, $0.indices) }, hair: try ribbons(g.hair), webs: try ribbons(g.webs), clearWebs: try ribbons(g.clearWebs),
            pieces: try Self.buffer(device, g.pieces.map(PieceRows.init)), eyes: g.look.eyes.isEmpty ? nil : try Self.buffer(device, g.look.eyes))
    }
    func shape(_ m: ShellMesh) throws -> Shape { try Self.shape(device, m.corners, m.indices) }
    func shape(_ m: FlowerMesh) throws -> Shape { try Self.shape(device, m.corners, m.indices) }

    // A picture.

    /// What is to be seen in the next picture. turn: which of the pictures on their way it is.
    func take(_ things: [Thing], turn: Int) throws {
        self.turn = turn; now = things.map { Drawn(thing: $0) }; var length = 0
        // First how much room it needs, then into it. 256 is what every chip, and the simulator, takes as a beginning.
        func room<T>(_ n: Int, _: T.Type) -> Int { let at = length; length += (max(1, n) * MemoryLayout<T>.stride + 255) & ~255; return at }
        for i in now.indices {
            switch now[i].thing {
            case .somebody(_, let s), .stone(_, let s):
                now[i].at = Places(bones: room(s.bones.count, Rows.self), hair: room(s.hair.count, Seen.Place.self), webs: room(s.webs.count, Seen.Place.self), clearWebs: room(s.clearWebs.count, Seen.Place.self), eyes: room(s.eyes.count, EyeNow.self), puffs: room(s.puffs.count, SIMD4<Float>.self), skin: room(1, SkinRows.self))
            case .shell: now[i].at.skin = room(1, EggRows.self)
            case .flowers: break
            }
        }
        guard length > 0 else { return }
        if (moving[turn]?.length ?? 0) < length { guard let b = device.makeBuffer(length: length * 3 / 2, options: .storageModeShared) else { throw Trouble("no memory for whoever lives here") }; b.label = "whoever lives here"; moving[turn] = b }
        let to = moving[turn]!.contents()
        func put<T>(_ l: [T], _ at: Int) { l.withUnsafeBytes { if let p = $0.baseAddress { to.advanced(by: at).copyMemory(from: p, byteCount: $0.count) } } }
        for d in now {
            switch d.thing {
            case .somebody(_, let s), .stone(_, let s):
                var skin = s.skin; skin.lips_snow.w = min(white, 0.9) * skin.lips_snow.w
                put(s.bones, d.at.bones); put(s.hair, d.at.hair); put(s.webs, d.at.webs); put(s.clearWebs, d.at.clearWebs); put(s.eyes, d.at.eyes); put(s.puffs, d.at.puffs); put([skin], d.at.skin)
            case .shell(_, let e): var e = e; e.more.x = min(white, 0.9); put([e], d.at.skin)
            case .flowers: break
            }
        }
    }

    private func look(_ corner: String, _ color: String?, samples: Int = 1, lamps: Bool = false, clear: Bool = false, feels: Bool = false) throws -> any MTLRenderPipelineState {
        let name = "\(corner) \(color ?? "") \(samples) \(lamps) \(clear) \(feels)"; if let p = looks[name] { return p }
        let values = MTLFunctionConstantValues(); for (i, on) in [lamps, clear, feels].enumerated() { var on = on; values.setConstantValue(&on, type: .bool, index: i) }
        let d = MTLRenderPipelineDescriptor(); d.label = name; d.vertexFunction = try library.makeFunction(name: corner, constantValues: values); d.depthAttachmentPixelFormat = depthFormat; d.rasterSampleCount = samples
        if let color {
            d.fragmentFunction = try library.makeFunction(name: color, constantValues: values); let c = d.colorAttachments[0]!; c.pixelFormat = format
            if clear { c.isBlendingEnabled = true; c.sourceRGBBlendFactor = .sourceAlpha; c.destinationRGBBlendFactor = .oneMinusSourceAlpha; c.sourceAlphaBlendFactor = .one; c.destinationAlphaBlendFactor = .oneMinusSourceAlpha }
        }
        let p = try device.makeRenderPipelineState(descriptor: d); looks[name] = p; return p
    }
    /// Everything that can be needed, so that no picture waits for the first who shivers. Takes a moment.
    func warm(samples: Int, lamps: Bool) throws {
        for clear in [false, true] { for feels in [false, true] { for corner in ["skin_corner", "ribbon_corner"] { _ = try look(corner, "skin", samples: samples, lamps: lamps, clear: clear, feels: feels) } } }
        for (a, b) in [("eye_corner", "eye"), ("puff_corner", "puff"), ("egg_corner", "egg"), ("flower_corner", "flower")] { _ = try look(a, b, samples: samples, lamps: lamps) }
        for a in ["skin_shadow", "ribbon_shadow", "egg_shadow", "flower_shadow"] { _ = try look(a, nil) }
    }

    private func draw(_ e: any MTLRenderCommandEncoder, _ s: Shape, moved at: Int? = nil, many: Int = 1) {
        e.setVertexBuffer(s.corners, offset: 0, index: 0); if let at { e.setVertexBuffer(moving[turn], offset: at, index: 2) }
        e.drawIndexedPrimitives(type: .triangle, indexCount: s.count, indexType: .uint32, indexBuffer: s.indices, indexBufferOffset: 0, instanceCount: many)
    }

    /// Their shadows.
    func cast(_ e: any MTLRenderCommandEncoder) throws {
        for d in now {
            switch d.thing {
            case .somebody(let b, _):
                e.setRenderPipelineState(try look("skin_shadow", nil)); draw(e, b.solid, moved: d.at.bones); if let c = b.clear { draw(e, c, moved: d.at.bones) }
                e.setRenderPipelineState(try look("ribbon_shadow", nil)); for (s, at) in [(b.hair, d.at.hair), (b.webs, d.at.webs), (b.clearWebs, d.at.clearWebs)] { if let s { draw(e, s, moved: at) } }
            case .shell(let s, _): e.setRenderPipelineState(try look("egg_shadow", nil)); draw(e, s, moved: d.at.skin)
            case .flowers(let s): e.setRenderPipelineState(try look("flower_shadow", nil)); draw(e, s)
            case .stone: break
            }
        }
    }

    /// Everything about them that is solid. stone: only those who are of stone, and otherwise all but them.
    func paint(_ e: any MTLRenderCommandEncoder, samples: Int, lamps: Bool, stone: Bool = false) throws {
        e.setCullMode(.none); e.setFrontFacing(.counterClockwise)
        for d in now {
            if case .stone = d.thing, !stone { continue }; if stone { guard case .stone = d.thing else { continue } }
            switch d.thing {
            case .somebody(let b, let s), .stone(let b, let s):
                tell(e, b, d)
                e.setRenderPipelineState(try look("skin_corner", "skin", samples: samples, lamps: lamps, feels: s.feels)); draw(e, b.solid, moved: d.at.bones)
                if b.hair != nil || b.webs != nil { e.setRenderPipelineState(try look("ribbon_corner", "skin", samples: samples, lamps: lamps, feels: s.feels)); if let h = b.hair { draw(e, h, moved: d.at.hair) }; if let w = b.webs { draw(e, w, moved: d.at.webs) } }
                if let eyes = b.eyes, !s.eyes.isEmpty {
                    e.setRenderPipelineState(try look("eye_corner", "eye", samples: samples, lamps: lamps)); e.setFragmentBuffer(moving[turn], offset: d.at.eyes, index: 2); e.setFragmentBuffer(eyes, offset: 0, index: 3); draw(e, b.few ? lowDome : dome, moved: d.at.eyes, many: s.eyes.count)
                }
                if !s.puffs.isEmpty { e.setRenderPipelineState(try look("puff_corner", "puff", samples: samples, lamps: lamps)); e.setVertexBuffer(moving[turn], offset: d.at.puffs, index: 2); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 72, instanceCount: s.puffs.count) }
            case .shell(let s, _):
                e.setRenderPipelineState(try look("egg_corner", "egg", samples: samples, lamps: lamps)); e.setFragmentBuffer(moving[turn], offset: d.at.skin, index: 2); draw(e, s, moved: d.at.skin)
            case .flowers(let s): e.setRenderPipelineState(try look("flower_corner", "flower", samples: samples, lamps: lamps)); draw(e, s)
            }
        }
    }
    /// What of them is seen through, after everything else in the picture.
    func paintClear(_ e: any MTLRenderCommandEncoder, samples: Int, lamps: Bool) throws {
        e.setCullMode(.none); e.setFrontFacing(.counterClockwise)
        for d in now {
            guard case .somebody(let b, let s) = d.thing, b.clear != nil || b.clearWebs != nil else { continue }
            tell(e, b, d)
            // The webs first: they lie in the sheets, and whoever comes first hides what is as far away.
            if let w = b.clearWebs { e.setRenderPipelineState(try look("ribbon_corner", "skin", samples: samples, lamps: lamps, clear: true, feels: s.feels)); draw(e, w, moved: d.at.clearWebs) }
            if let c = b.clear { e.setRenderPipelineState(try look("skin_corner", "skin", samples: samples, lamps: lamps, clear: true, feels: s.feels)); draw(e, c, moved: d.at.bones) }
        }
    }
    /// What the pixels of somebody ask.
    private func tell(_ e: any MTLRenderCommandEncoder, _ b: Body, _ d: Drawn) { e.setFragmentBuffer(b.pieces, offset: 0, index: 3); e.setFragmentBuffer(moving[turn], offset: d.at.skin, index: 4) }
}
