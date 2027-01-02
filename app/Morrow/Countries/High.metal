// High meadow: an island with flowers on it, others far off, and a white sea of clouds round them, which can rise over the edge and take everything but whoever
// lives here. Countries/High.swift in the core names these functions. The pool is `pool_water` in Kit.metal.
//
// Texture 10 is the heaps of clouds from above: how high each place is, and which way it falls off. 9 is the outline of whoever lives here, kept as a shadow map.
#include "../Kit/Kit.h"

/// `HighTold` in Countries/High.swift, where each name is explained. The water comes first, for `pool_water`.
struct HighTold {
    Pond pond;
    float4 sea_mist_giant;
    float4 go, back;
    float4 giant, right, head;
    float4 rock, rock2, rock3, rock4, petal, petal2, gold, gold2, pale, pale2, heart, deep;
    float4 halo, halo2, big, big2;
};

/// How far the edge of our island is from its middle, in a direction: `High.edge`.
inline float edge_of(float a) { return 6.5f + 0.9f * sin(a * 2.0f + 0.9f) + 0.55f * sin(a * 3.0f + 2.1f) + 0.3f * sin(a * 7.0f + 0.4f) + 0.15f * sin(a * 13.0f + 1.0f) + 0.07f * sin(a * 29.0f); }
constant float2 island_middle = {0.5f, 1.2f};

/// The mesh ends at the island's edge. Bare stone near that, and on the paths.
fragment half4 high_ground(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant HighTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], texture2d<float> tracks [[texture(2)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 p = in.at; float2 v = p.xz - island_middle; float within = edge_of(atan2(v.x, v.y)) - length(v), dim = f.hour.dim_moon_heat.x;
    half s = half(step(0.48f, soft(noise, p.xz * float2(1.7f, 0.8f)) * 0.6f + soft(noise, p.xz * float2(4.6f, 2.0f) + 3.0f) * 0.4f)); half3 a = mix(color(f.hour.root), color(f.hour.ground), s), b = mix(color(f.hour.root2), color(f.hour.ground2), s);
    bool bare = tracks.sample(once, p.xz / f.drift_world_fear.z + 0.5f).y >= 0.5f; if (!bare && within <= 0.66f) bare = within <= 0.16f + 0.5f * soft(noise, p.xz * 1.7f);
    if (bare) { half pebble = half(step(0.74f, soft(noise, p.xz * 5.0f))); a = mix(color(m.rock), color(m.rock3), pebble); b = mix(color(m.rock2), color(m.rock4), pebble); }
    half hand = half(step(0.34f, finger_on(f, p.xz, 1.5f) - 0.14f * soft(noise, p.xz * 9.0f))); a = mix(a, mix(a, color(f.hour.root2), 0.72h), hand); b = mix(b, color(f.hour.root2) * 0.6h, hand);
    return two_tones(f, noise, shade, own, p, normalize(in.normal), a, b, dim < 0.2f ? 0.3f : dim < 0.7f ? 0.12f : -0.03f);
}

/// Marked: 1 rock, which has beds, and every second one is a little darker; 0 meadow.
inline half4 rock_color(OnThing in, bool front, constant Frame &f, constant HighTold &m, texture2d<float> noise, depth2d<float> shade, depth2d<float> own) {
    float3 p = in.at, n = normalize(in.normal); if (!front) n = -n; half3 a = color(f.hour.ground), b = color(f.hour.ground2);
    if (in.mark.x > 0.5f) { half s = half(step(0.8f, fract(p.y * 0.5f + 0.35f * soft(noise, p.xz * 0.3f) + 0.1f * sin(p.x * 0.9f + p.z * 0.7f)))); a = mix(color(m.rock), color(m.rock3), s); b = mix(color(m.rock2), color(m.rock4), s); }
    return two_tones(f, noise, shade, own, p, n, a, b, 0.1f);
}
fragment half4 high_rock(OnThing in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], constant HighTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) { return rock_color(in, front, f, m, noise, shade, own); }
/// The others: a name of their own, because nobody sees them any more when the cloud is up.
fragment half4 high_away(OnThing in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], constant HighTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) { return rock_color(in, front, f, m, noise, shade, own); }

fragment half4 high_cushion(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant HighTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 p = in.at, n = normalize(in.normal); float2 g = float2(atan2(n.x, n.z) * 3.2f, n.y * 5.0f) + p.xz * 3.0f, c = floor(g), q = g - c - 0.5f; half s = half(step(length(q + 0.3f * (float2(chance(c), chance(c + 7.0f)) - 0.5f)), 0.27f) * step(0.25f, n.y));
    return two_tones(f, noise, shade, own, p, n, mix(color(f.hour.root), color(m.petal), s), mix(color(f.hour.root2), color(m.petal2), s), 0.16f);
}

fragment half4 high_sky(InSky in [[stage_in]], constant Frame &f [[buffer(1)]], constant HighTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]]) {
    float3 v = normalize(in.way); half3 c = bands_at(f, v, fwidth(v.y)), disc = color(f.hour.disc); float mist = m.sea_mist_giant.y;
    float s = acos(clamp(dot(v, f.sun.xyz), -1.0f, 1.0f)), e = fwidth(s), R = mix(0.055f, 0.068f, f.hour.dim_moon_heat.y) * f.band_disc_pale_go.y;
    c = mix(c, mix(c, disc, 0.16h), half(ramp(R * 1.7f + e, R * 1.7f - e, s))); c = stars_in(f, mix(c, disc, half(ramp(R + e, R - e, s))), v);
    float a = atan2(v.x, -v.z), y = v.y + 0.05f * soft(noise, float2(a * 9.0f + f.eye_time.w * 0.05f, 2.0f)) + 0.02f * soft(noise, float2(a * 30.0f, 8.0f)), w = fwidth(y) + 1e-4f, k = mist * 0.62f;
    if (mist > 0.005f) { half3 far = color(f.hour.far); c = mix(c, far, half(ramp(k + w, k - w, y))); c = mix(c, mix(far, color(f.hour.cloud), 0.35h), half(ramp(k * 0.62f + w, k * 0.62f - w, y))); }
    return done(c);
}

// The sea.

constexpr sampler tiled(filter::linear, mip_filter::linear, address::repeat);
/// How high the clouds are at a place so far off, and which way they fall off: heaps near by, and larger ones far off.
inline float3 heap(constant HighTold &m, texture2d<float> heaps, float2 p, float far) {
    float3 a = heaps.sample(tiled, (p - m.go.xy) / 46.0f, level(min(log(max(far, 50.0f) * 0.02f) * 1.442695f, 4.0f))).xyz, b = heaps.sample(tiled, (p - m.go.xy * 1.4f) / 243.8f + 0.37f, level(0.0f)).xyz; float f = ramp(12.0f, 48.0f, far);
    return float3(a.x * (1.0f - 0.8f * f) + b.x * 1.1f * f, a.yz * (1.0f - 0.8f * f) + b.yz * (0.34f * f));
}
struct OnSea { float4 position [[position]]; float3 at; float far, wall; };
vertex OnSea high_sea_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], constant HighTold &m [[buffer(4)]], texture2d<float> heaps [[texture(10)]], uint id [[vertex_id]]) {
    float2 q = float3(corners[id].at).xz + float2(0.0f, -1.0f); float mist = m.sea_mist_giant.y, far = length(q - f.eye_time.xz); float3 h = heap(m, heaps, q, far);
    // It leaves a room round whoever is there, as long as from them to the lens, and stands up behind them.
    float2 a = f.seen.xy, v = f.eye_time.xz - a; float s = clamp(dot(q - a, v) / dot(v, v), 0.0f, 1.2f), off = length(q - a - v * s), room = ramp(m.back.z * 0.35f, m.back.z * 0.95f, off);
    float back = ramp(m.back.z * 0.7f, m.back.z * 1.5f, dot(q - a, -normalize(v))) * ramp(m.back.z * 6.0f, m.back.z * 3.0f, length(q - a));
    float y = -2.5f + h.x * (1.0f + 0.35f * mist) + mist * (2.65f * room * ramp(60.0f, 20.0f, far) + back * m.back.w) - (1.0f - room) * mist * 1.2f;
    OnSea o; o.at = float3(q.x, y, q.y); o.far = far; o.wall = back * mist; o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
/// Heaps seen from the front: round ones, each as crisp as a coin. Gives the way the nearest one looks here.
inline float3 lump(float2 p) {
    float2 i = floor(p); float top = -1.0f; float3 o = float3(0.0f, 0.0f, 1.0f);
    for (int y = -1; y < 2; y++) for (int x = -1; x < 2; x++) {
        float2 c = i + float2(float(x), float(y)); float4 H = float4(chance(c), chance(c + 17.0f), chance(c + 31.0f), chance(c + 47.0f)); float r = 0.62f + 0.34f * H.x; float2 d = p - c - 0.5f - 0.55f * (H.yz - 0.5f); float q = r * r - dot(d, d);
        if (q <= 0.0f) continue; q = sqrt(q); float h = q + 0.5f * H.w; if (h > top) { top = h; o = float3(d, q) / r; }
    }
    return o;
}
fragment half4 high_sea(OnSea in [[stage_in]], constant Frame &f [[buffer(1)]], constant HighTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]],
                        texture2d<float> heaps [[texture(10)]], depth2d<float> outline [[texture(9)]]) {
    // Once the cloud is all there, it is a wall that looks the way its lumps do, and nobody sees the heaps in it.
    float3 p = in.at, h = m.sea_mist_giant.y >= 1.0f && in.wall > 0.1f ? float3(1.0f, 0.0f, 0.0f) : heap(m, heaps, p.xz, in.far), n = normalize(float3(-h.y, 1.0f, -h.z)), R = float3(normalize(f.across.xyz).x, 0.0f, normalize(f.across.xyz).z), F = float3(-f.ahead.x, 0.0f, -f.ahead.z); float mist = m.sea_mist_giant.y, giant = m.sea_mist_giant.z, wall = step(0.1f, in.wall);
    if (mist > 0.01f && in.wall > 0.1f) { float3 w = lump((float2(dot(p, R), p.y) - float2(m.go.x * 0.5f, 0.0f)) / m.back.z * 1.5f); n = normalize(R * w.x + float3(0.0f, w.y + 0.12f, 0.0f) + F * w.z); }
    float t = edge(dot(n, f.sun.xyz) - mix(m.sea_mist_giant.x, 0.2f, wall)) * step(0.5f, shaded(f, shade, own, p, float3(0.0f, 1.0f, 0.0f))); half3 a = color(f.hour.cloud), b = color(f.hour.cloud2);
    float2 q = p.xz + f.sun.xz * ((0.4f - p.y) / max(f.sun.y, 0.3f) * 1.9f) - island_middle; t *= mix(step(edge_of(atan2(q.x, q.y)) + 0.25f * sin(p.x * 1.3f), length(q)), 1.0f, mist); // our island lies on the clouds as a shadow
    b = mix(b, color(m.deep), half(step(h.x, 0.22f) * step(in.far, 70.0f) * (1.0f - mist)));
    if (giant > 0.01f) { // the large one, and the rings round its head
        float3 o = p - m.giant.xyz; float2 u = float2(dot(o, m.right.xyz), o.y) / m.giant.w; float2 at = float2(u.x + 0.5f, 1.0f - u.y), e = min(at, 1.0f - at); half3 halo = color(m.halo), halo2 = color(m.halo2);
        float there = 0.0f; if (min(e.x, e.y) >= 0.0f) for (int i = 0; i < 4; i++) there += 0.25f * (1.0f - outline.sample_compare(against, at + float2(i % 2 == 0 ? -0.0008f : 0.0008f, i < 2 ? -0.0008f : 0.0008f), 0.999f, level(0.0f)));
        float r = length(u - m.head.xy) / m.head.z, grow = giant * 1.04f;
        half ring = half(step(1.9f, r) * step(r, 2.45f) * step(r, grow * 2.5f)), ring2 = half(step(2.45f, r) * step(r, 2.85f) * step(r, grow * 2.9f)), within = half(step(r, 1.9f * grow));
        a = mix(a, halo, within * 0.5h); b = mix(b, mix(b, halo, 0.4h), within); a = mix(a, halo, ring); b = mix(b, mix(b, halo, 0.7h), ring); a = mix(a, halo2, ring2 * 0.85h); b = mix(b, mix(b, halo2, 0.6h), ring2);
        half figure = half(ramp(0.35f, 0.65f, there) * step(0.0f, -dot(o, F)) * step(1.0f - giant, 0.5f)); a = mix(a, color(m.big), figure); b = mix(b, color(m.big2), figure);
    }
    return done(away(f, mix(b, a, half(t)), p));
}

// One cloud that comes up to a finger: a heap of balls, each a square that faces the lens and knows that it is round. One row each: its middle, and how large it is.

struct InPuff { float4 position [[position]]; float2 u; float3 middle [[flat]]; float3 x [[flat]]; float3 y [[flat]]; float3 z [[flat]]; float radius [[flat]]; };
vertex InPuff high_puff_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *balls [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 b = balls[i]; InPuff o; o.middle = b.xyz; o.radius = b.w; o.z = normalize(f.eye_time.xyz - b.xyz); o.x = normalize(cross(float3(0.0f, 1.0f, 0.0f), o.z)); o.y = cross(o.z, o.x); o.u = float3(corners[id].at).xy * 1.04f;
    o.position = f.to_picture * float4(b.xyz + (o.x * o.u.x + o.y * o.u.y) * b.w, 1.0f); return o;
}
/// A ball stands nearer than the square it is drawn on, so the GPU may still leave out what is hidden.
struct PuffPixel { half4 color [[color(0)]]; float depth [[depth(less)]]; };
fragment PuffPixel high_puff(InPuff in [[stage_in]], constant Frame &f [[buffer(1)]]) {
    float2 u = in.u; float r = length(u), a = fwidth(r), cover = ramp(1.0f, 1.0f - a * 1.5f, r) * step(0.01f, in.radius); float3 n = in.x * u.x + in.y * u.y + in.z * sqrt(max(0.0f, 1.0f - r * r)), p = in.middle + n * in.radius;
    float l = dot(n, f.sun.xyz) - 0.05f, w = fwidth(l); float4 at = f.to_picture * float4(p, 1.0f); PuffPixel o; o.color = half4(done(away(f, mix(color(f.hour.cloud2), color(f.hour.cloud), half(ramp(-w, w, l))), p)).xyz, half(cover)); o.depth = at.z / at.w; return o;
}

// What grows.

vertex OnSprout high_grass_corner(const device float4 *shape [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *plants [[buffer(2)]], constant uint &first [[buffer(3)]],
                                  texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]], texture2d<float> tracks [[texture(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 plant = plants[first + i]; Ground g = ground_at(f, land, tracks, plant); return sprout(f, noise, g, plant, shape[id], 0.17f * plant.w * (1.0f - 0.8f * g.track.y) * (1.0f - 0.6f * g.track.x), 1.0f, false);
}
fragment half4 high_grass(OnSprout in [[stage_in]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    half low = half(step(in.high, 0.4f)), over = half(step(0.5f, in.windy * in.high * (0.7f + in.own_chance)));
    return sprout_color(f, noise, shade, own, in, mix(mix(color(f.hour.ground), color(f.hour.root), low), color(f.hour.flash), over), mix(color(f.hour.ground2), color(f.hour.root2), low));
}
/// Which kind of flower one is depends on where it stands. That is told in place of the wind, which they don't show.
vertex OnSprout high_flower_corner(const device float4 *shape [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *plants [[buffer(2)]], constant uint &first [[buffer(3)]],
                                   texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]], texture2d<float> tracks [[texture(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 plant = plants[first + i]; Ground g = ground_at(f, land, tracks, plant); OnSprout o = sprout(f, noise, g, plant, shape[id], 0.27f * plant.w * (1.0f - 0.85f * g.track.y) * (1.0f - 0.5f * g.track.x), 0.55f, false);
    o.windy = soft(noise, g.q * 0.62f + 9.0f) + (o.own_chance - 0.5f) * 0.07f; return o;
}
fragment half4 high_flower(OnSprout in [[stage_in]], constant Frame &f [[buffer(1)]], constant HighTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    half3 a, b; float q = in.windy; bool golden = q > 0.44f && q < 0.6f;
    if (in.kind < 1.5f) { a = color(f.hour.ground); b = color(f.hour.ground2); } else if (in.kind > 2.5f) { a = golden ? color(m.gold2) : color(m.heart); b = mix(color(m.gold2), color(m.petal2), 0.4h); }
    else if (q < 0.44f) { a = color(m.petal); b = color(m.petal2); } else if (q < 0.6f) { a = color(m.gold); b = color(m.gold2); } else { a = color(m.pale); b = color(m.pale2); }
    return sprout_color(f, noise, shade, own, in, a, b);
}
