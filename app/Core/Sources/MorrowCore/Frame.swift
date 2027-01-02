// What the shaders are told of one picture, and the list of what is to be drawn. Nothing here knows Metal.
//
// `Frame` and `Hour` lie in memory as the structs of the same names in Morrow/Look.h: only rows of four floats, the same names in the same
// order. A test compares the two files.

import struct MorrowBeasts.Boxed

public typealias F4 = SIMD4<Float>

/// The colors of the hour. The one place they come from, for every surface.
public struct Hour: Sendable {
    public var sky = F4.zero, high = F4.zero, mid = F4.zero, low = F4.zero, far = F4.zero, cloud = F4.zero, cloud2 = F4.zero, disc = F4.zero
    public var ground = F4.zero, ground2 = F4.zero, root = F4.zero, root2 = F4.zero, flash = F4.zero, ridge = F4.zero, ridge2 = F4.zero
    public var water = F4.zero, water2 = F4.zero, veil = F4.zero
    public var stone = F4.zero, stone2 = F4.zero, crack = F4.zero, ember = F4.zero, gold = F4.zero
    /// How dark it is, how much the disc is a moon, how much the ground glows.
    public var dim_moon_heat = F4.zero
}

public struct Columns: Sendable {
    public var a = F4.zero, b = F4.zero, c = F4.zero, d = F4.zero
    init(_ m: Matrix) { a = F4(m.a); b = F4(m.b); c = F4(m.c); d = F4(m.d) }
    init() {}
}

public struct Frame: Sendable {
    public var hour = Hour()
    /// From the world into the picture, and into both shadow maps.
    public var to_picture = Columns(), to_shade = Columns(), to_own = Columns()
    /// Where the eye is, and the time. Then the way through the middle of the picture, and from there to its right edge and its upper one.
    public var eye_time = F4.zero, ahead = F4.zero, across = F4.zero, upward = F4.zero
    public var sun = F4.zero
    /// Where air begins, how thick it is, in how many steps, and how much clouds shade the land.
    public var air_clouds = F4.zero
    /// Where the shadows of clouds have drifted to, how wide the world is, how afraid somebody is.
    public var drift_world_fear = F4.zero
    /// Who is not to be hidden by plants: x, z, how wide, how much.
    public var seen = F4.zero
    /// 1 / size and reach of the country's shadow map, then of the small one.
    public var shade_own = F4.zero
    /// How high the middle band of the sky ends, how large its disc is, how pale clouds are, and how far they have gone round.
    public var band_disc_pale_go = F4.zero
    /// What the clouds stand round.
    public var center = F4.zero
    /// Direction, strength and scale; how far the air has moved, and the wind's own time.
    public var wind = F4.zero, wind_moved = F4.zero
    public var gust = (F4.zero, F4.zero, F4.zero), gust_way = (F4.zero, F4.zero, F4.zero)
    public var push = (F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero)
    /// Small lights: where and how far they reach, and their color.
    public var lamp = (F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero), lamp_color = (F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero)
    /// Things that move: where they are and how large, and their turns. A ball, an apple, a blanket.
    public var prop = (F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero), prop_turn = (F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero)
    /// Rings on the water: x, z, how old, how strong.
    public var ring = (F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero)
    /// Light that is the exception: no sun comes down but through these holes in the leaves. x, z, how wide, and a 1 in the first one's last place where it
    /// is so. And what distance turns into there, the higher one looks, instead of one color; again with a 1.
    public var shaft = (F4.zero, F4.zero, F4.zero, F4.zero), roof = F4.zero
    /// Into the country's wide shadow map, for what lies further off than the sharp one reaches; 1 / its size, its reach, and a 1 if there is one. Both lie in one
    /// texture, the wide one below the other.
    public var to_far = Columns(), far_shade = F4.zero
    /// Somebody who is only of stone: their two tones, and in the second how much of their own colors is gone. 0: they are alive.
    public var statue = F4.zero, statue2 = F4.zero
    /// A finger on the land (Kit/Finger.swift). A circle round all it does: x, z, how wide, 0 if it does nothing. The places it has been at: x, z, how wide, below 0
    /// where a way begins, and how far plants are bent there. Rings that run outward through them: x, z, how far, how strong; and how wide each of them is.
    public var touched = F4.zero, mark = (F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero)
    public var burst = (F4.zero, F4.zero, F4.zero), burst_wide = F4.zero
}

/// A kind of surface: each has one way to be drawn.
public enum Surface: Int, Sendable, CaseIterable { case windGround, ridge, paper, crown, water, ball, grass, sky, clouds, prop, cloth, seeds, birds }

/// Something to be drawn. What it is made of lies in the place's `meshes`; plants, sky and clouds have none.
public struct Item: Sendable {
    public enum Shadow: Sendable { case none, still, living }
    /// slot: which of the frame's props it is. casts: and which of them throws its shadow.
    public let surface: Surface, mesh: Int?, shadow: Shadow, slot, casts: Int
    init(_ surface: Surface, _ mesh: Int? = nil, shadow: Shadow = .none, slot: Int = 0, casts: Int? = nil) { self.surface = surface; self.mesh = mesh; self.shadow = shadow; self.slot = slot; self.casts = casts ?? slot }
}

/// One picture, ready to be drawn by whoever can.
public struct Picture: Sendable {
    @Boxed public var frame = Frame()
    public var items: [Item] = [], plants: [Planting.Range] = []
    /// What has to reach the graphics card first.
    public var fresh: [Planting.Fresh] = [], tracks: Tracks.Patch?
    /// What has another shape in every picture: the corners of a cloth, where the seeds are, and three rows for each bird.
    public var cloth: [Vertex] = [], seeds: [F4] = [], birds: [F4] = []
    /// What only this country has (Kit/Setting.swift).
    @Boxed public var setting: Setting.Drawn? = nil
    /// And what has come there, with the weather (Kit/There.swift).
    @Boxed public var guests: Setting.Drawn? = nil
    /// The country's shadow map is drawn again only when the light or the place has moved.
    public var shade = false
}
