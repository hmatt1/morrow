// Giant wood: bark in long folds, ferns, a pool, and light that one sees in the air. Countries/Wood.swift in the core names these functions. That it is dark
// wherever no shaft comes down, and that distance has the color of leaves, every surface knows by itself: `shaft_at` and `roof` in Look.h.
#include "../Kit/Kit.h"

/// `WoodTold` in Countries/Wood.swift.
struct WoodTold { float4 bark, bark2, rill, rill2, fern, fern2, cap, cap2; float4 beam_air; float4 gone[5]; float4 ring[10]; };

/// Whether the light comes to a place at all, whatever else throws its shadow there: for leaves, which are too many for that.
inline float comes(constant Frame &f, texture2d<float> noise, float3 p) { return open_sky(f, noise, p.xz + f.sun.xz * (-p.y / max(f.sun.y, 0.2f))); }

fragment half4 wood_ground(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    half s = half(step(0.54f, soft(noise, in.at.xz * float2(0.9f, 1.3f))));
    half d = half(step(0.34f, finger_on(f, in.at.xz, 1.3f) - 0.16f * soft(noise, in.at.xz * 9.0f))); // moss that has been pressed is dark for a moment
    return two_tones(f, noise, shade, own, in.at, normalize(in.normal), mix(mix(color(f.hour.ground), color(f.hour.root), s), color(f.hour.root2), d * 0.75h), mix(mix(color(f.hour.ground2), color(f.hour.root2), s), color(f.hour.root2) * 0.7h, d), 0.3f);
}
/// Trunks so far off that they are only dark.
fragment half4 wood_far(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant WoodTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]]) { return done(away(f, noise, color(w.bark2), in.at)); }

// Bark. mark: how far round the trunk, how far along it, and which trunk it is. One that hides somebody isn't drawn with the others, but after everything else
// and with holes in it: so nothing here needs discard.

inline OnThing bark_at(constant Frame &f, constant WoodTold &w, Corner c, bool curtain) {
    OnThing o; o.at = float3(c.at); o.normal = float3(c.normal); o.mark = float3(c.lit); int i = int(o.mark.z + 0.5f); float gone = w.gone[i / 4][i % 4]; bool here = curtain ? gone > 0.0f && gone < 0.88f : gone <= 0.0f;
    o.position = here ? f.to_picture * float4(o.at, 1.0f) : float4(2.0f, 2.0f, 2.0f, 1.0f); return o; // all corners at one place: nothing of it is drawn
}
vertex OnThing bark_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], constant WoodTold &w [[buffer(4)]], uint id [[vertex_id]]) { return bark_at(f, w, corners[id], false); }
vertex OnThing curtain_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], constant WoodTold &w [[buffer(4)]], uint id [[vertex_id]]) { return bark_at(f, w, corners[id], true); }
/// moss: how much of it there is at that height. It grows on whatever looks up.
inline half4 bark_color(constant Frame &f, constant WoodTold &w, texture2d<float> noise, depth2d<float> shade, depth2d<float> own, OnThing in, float moss) {
    float2 u = in.mark.xy; float3 n = normalize(in.normal); float q = soft(noise, float2(u.x * 3.2f, u.y * 0.22f + u.x)) * 0.7f + soft(noise, float2(u.x * 7.1f, u.y * 0.3f)) * 0.3f;
    half s = half(step(0.56f, q)), m = half(step(0.62f, n.y * 1.5f + moss + 0.5f * soft(noise, float2(u.x * 5.0f, in.at.y * 1.5f))));
    return two_tones(f, noise, shade, own, in.at, n, mix(mix(color(w.bark), color(w.rill), s), color(f.hour.ground), m), mix(mix(color(w.bark2), color(w.rill2), s), color(f.hour.ground2), m), 0.12f);
}
/// 1 where the curtain still hangs.
inline half hangs(constant WoodTold &w, texture2d<float> noise, OnThing in) { int i = int(in.mark.z + 0.5f); return half(step(w.gone[i / 4][i % 4], 0.12f + 0.76f * soft(noise, float2(in.mark.x * 5.0f, in.at.y * 1.7f)))); }
fragment half4 bark(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant WoodTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    return bark_color(f, w, noise, shade, own, in, 0.75f - in.at.y * 0.42f);
}
fragment half4 root_bark(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant WoodTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    return bark_color(f, w, noise, shade, own, in, 0.35f);
}
fragment half4 bark_curtain(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant WoodTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    half4 c = bark_color(f, w, noise, shade, own, in, 0.75f - in.at.y * 0.42f); c.w = hangs(w, noise, in); return c;
}
fragment half4 root_curtain(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant WoodTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    half4 c = bark_color(f, w, noise, shade, own, in, 0.35f); c.w = hangs(w, noise, in); return c;
}

/// Where rain has stayed: dark, with leaves in it upside down, and bright where the light falls on it. The ground hides what of it lies under the land.
fragment half4 wood_pool(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant WoodTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]]) {
    float3 p = in.at; float deep = p.y - land.sample(once, p.xz / f.drift_world_fear.z + 0.5f).x; half3 a = color(f.hour.water), b = color(f.hour.water2);
    half3 c = mix(a, mix(a, color(w.fern), 0.42h), half(step(0.52f, soft(noise, p.xz * float2(1.1f, 3.4f) + 4.0f))));
    c = mix(c, b, half(comes(f, noise, p) * 0.75f)); c = mix(c, b, half(step(deep, 0.012f) * 0.6f)); c = mix(c, b, half(rings_at(w.ring, p.xz, length(p - f.eye_time.xyz))));
    return done(away(f, noise, c, p));
}

// Ferns, sorrel and toadstools. Each leaflet asks for itself whether the light comes to it.

/// As high as a house, and it bows out of the way of whoever we look at.
vertex OnSprout fern_corner(const device float4 *shape [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *plants [[buffer(2)]], constant uint &first [[buffer(3)]],
                            texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]], texture2d<float> tracks [[texture(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 plant = plants[first + i]; Ground g = ground_at(f, land, tracks, plant); float2 to = f.eye_time.xz - f.seen.xy, v = g.q - f.seen.xy; float far = length(to); to /= far;
    float al = dot(v, to), of = abs(dot(v, float2(-to.y, to.x))), s = 1.0f - 0.92f * ramp(-0.3f, 0.5f, al) * ramp(3.1f, 2.0f, of) * step(al, far + 2.0f);
    return sprout(f, noise, g, plant, shape[id], 3.1f * plant.w * s, 0.3f, true);
}
vertex OnSprout undergrowth_corner(const device float4 *shape [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *plants [[buffer(2)]], constant uint &first [[buffer(3)]],
                                   texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]], texture2d<float> tracks [[texture(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 plant = plants[first + i]; return sprout(f, noise, ground_at(f, land, tracks, plant), plant, shape[id], 0.62f * plant.w, 0.5f, true);
}
vertex OnSprout sorrel_corner(const device float4 *shape [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *plants [[buffer(2)]], constant uint &first [[buffer(3)]],
                              texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]], texture2d<float> tracks [[texture(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 plant = plants[first + i]; return sprout(f, noise, ground_at(f, land, tracks, plant), plant, shape[id], 0.15f * plant.w, 0.3f, false);
}
vertex OnSprout toadstool_corner(const device float4 *shape [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *plants [[buffer(2)]], constant uint &first [[buffer(3)]],
                                 texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]], texture2d<float> tracks [[texture(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 plant = plants[first + i]; return sprout(f, noise, ground_at(f, land, tracks, plant), plant, shape[id], 0.46f * plant.w, 0.12f, true);
}
fragment half4 fern(OnSprout in [[stage_in]], constant Frame &f [[buffer(1)]], constant WoodTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]]) {
    half t = half(comes(f, noise, in.at)), side = half(step(0.5f, fract((in.kind + 0.25f) * 0.5f))); // the two sides of its fold
    return done(away(f, noise, mix(mix(color(w.fern2), color(f.hour.ground2), side), mix(color(w.fern), color(f.hour.ground), side), t), in.at));
}
fragment half4 sorrel(OnSprout in [[stage_in]], constant Frame &f [[buffer(1)]], constant WoodTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]]) {
    half t = half(comes(f, noise, in.at)), side = half(step(0.5f, in.kind) * step(in.kind, 1.5f)); half3 a = mix(color(w.fern), color(f.hour.flash), side * 0.6h), b = mix(color(w.fern2), mix(color(f.hour.ground2), color(w.fern), 0.28h), 0.45h + 0.55h * side);
    if (in.kind > 1.5f) { a = color(f.hour.root); b = color(f.hour.root2); }
    return done(away(f, noise, mix(b, a, t), in.at));
}
fragment half4 toadstool(OnSprout in [[stage_in]], constant Frame &f [[buffer(1)]], constant WoodTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]]) {
    float t = comes(f, noise, in.at), part = floor(in.kind * 0.5f), x = (in.kind - part * 2.0f) * 2.0f - 1.0f, round = edge(x * f.sun.x + sqrt(max(0.0f, 1.0f - x * x)) * f.sun.y * 0.62f - 0.22f); half3 a = color(w.cap), b = color(w.cap2);
    if (part > 0.5f) t *= round; else { a = mix(a, color(w.bark), 0.3h); b = mix(b, color(w.bark2), 0.4h); }
    if (part > 1.5f) { t = 0.0f; b = mix(b, color(w.bark2), 0.6h); }
    return done(away(f, noise, mix(b, a, half(t)), in.at));
}

// The light in the air. Two rows each: where it comes down, and how wide it is; which way its breadth lies, and how far open its hole is.

struct InBeam { float4 position [[position]]; float x; float which [[flat]]; float on [[flat]]; };
vertex InBeam beam_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *beams [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 a = beams[i * 2], s = beams[i * 2 + 1]; float3 c = float3(corners[id].at); InBeam o; o.x = c.x; o.which = float(i); o.on = s.w;
    o.position = f.to_picture * float4(a.xyz + s.xyz * c.x * a.w * 1.12f + f.sun.xyz * (c.y * 80.0f - 3.0f), 1.0f); return o;
}
/// A flat band, with a few lighter bands in it where the leaves leave more room.
fragment half4 beam(InBeam in [[stage_in]], constant Frame &f [[buffer(1)]], constant WoodTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]]) {
    float x = in.x, n = in.which, t = f.eye_time.w, e = fwidth(x) * 0.8f, within = ramp(1.0f + e, 1.0f - e, abs(x) * 1.06f), a = soft(noise, float2(x * 2.3f + n * 7.3f + t * 0.025f, 3.5f + n)), b = soft(noise, float2(x * 5.1f - n * 3.1f - t * 0.035f, 9.5f + n));
    return half4(done(color(w.beam_air)).xyz, half(w.beam_air.w * (0.55f + 0.45f * ramp(-e * 2.0f, e * 2.0f, a - 0.5f) + 0.35f * ramp(-e * 4.0f, e * 4.0f, b - 0.62f)) * within * in.on));
}
/// Dust. Three rows each: its own chance, and the two of its shaft.
struct InDust { float4 position [[position]]; };
vertex InDust dust_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *dust [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 c = dust[i * 3], a = dust[i * 3 + 1], s = dust[i * 3 + 2]; float t = f.eye_time.w, r = a.w * 0.82f; float3 up = f.sun.xyz, v = float3(corners[id].at);
    float3 p = a.xyz + up * (fract(c.y - t * 0.008f * (0.5f + c.w)) * 5.5f) + s.xyz * r * (c.x * 0.9f + 0.12f * sin(t * 0.31f + c.w * 40.0f)) + cross(s.xyz, up) * r * (c.z * 0.9f + 0.12f * sin(t * 0.23f + c.w * 70.0f));
    float z = length(p - f.eye_time.xyz), k = (0.010f + 0.012f * c.w) * abs(sin(t * (0.5f + c.w) + c.w * 30.0f)) * s.w * ramp(1.0f, 3.0f, z) * (0.6f + z * 0.07f);
    InDust o; o.position = f.to_picture * float4(p + (normalize(f.across.xyz) * v.x + normalize(f.upward.xyz) * v.y) * k, 1.0f); return o;
}
fragment half4 dust(InDust in [[stage_in]], constant Frame &f [[buffer(1)]]) { return done(color(f.hour.disc)); }

/// What little there is of the sky, and the roof of leaves before it.
fragment half4 wood_sky(InSky in [[stage_in]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]]) {
    float3 v = normalize(in.way); half3 leaves = roof(f, noise, v); return done(mix(bands_at(f, v, fwidth(v.y)), leaves, step(0.01h, distance(leaves, color(f.hour.far)))));
}
