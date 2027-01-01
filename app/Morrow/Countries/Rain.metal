// Rain terraces: earth and water of the steps, leaves as large as roofs, rice, rain that falls only where the cloud is and not under a leaf, and frogs.
// Countries/Rain.swift in the core names these functions.
#include "../Kit/Kit.h"

/// `RainTold` in Countries/Rain.swift, where each name is explained.
struct RainTold {
    float4x4 to_mirror;
    float4 leaf[8];
    float4 rain;
    float4 ring[10];
    float4 bank, bank2, mist, top, top2, vein, vein2, under, under2, rice, rice2, stem, stem2, drop, frog, frog2;
};

/// 1 under one of the leaves.
inline float dry(constant RainTold &w, float3 p) { float s = 0.0f; for (int i = 0; i < 8; i++) { float2 q = p.xz - w.leaf[i].xy; s = max(s, step(dot(q, q), w.leaf[i].z * w.leaf[i].z) * step(p.y, w.leaf[i].w)); } return s; }
/// How hard it rains at a place: only under the cloud, whose edge goes over the land.
inline float rains(constant Frame &f, constant RainTold &w, texture2d<float> noise, float2 p) { return w.rain.x * step(0.5f, cloudy(f, noise, p)); }
/// A plain moon, only at night.
inline half3 night_moon(constant Frame &f, half3 c, float3 v, float a) {
    float s = length(v - normalize(float3(-0.08f, 0.1f, -1.0f))), k = ramp(0.55f, 0.8f, f.hour.dim_moon_heat.y); half3 d = color(f.hour.disc); c = mix(c, d, half((1.0f - ramp(0.1f - a, 0.1f + a, s)) * 0.16f * k)); return mix(c, d, half((1.0f - ramp(0.064f - a, 0.064f + a, s)) * k));
}
fragment half4 rain_sky(InSky in [[stage_in]], constant Frame &f [[buffer(1)]]) { float3 v = normalize(in.way); float a = fwidth(v.y); return done(night_moon(f, stars_in(f, bands_at(f, v, a), v), v, a + 1e-4f)); }

// The steps. what: 0 wall, 1 rim, 2 water; how far up or back it is; which step. next: how far to the next wall, how high that is, how far along the hill.

struct OnStep { float4 position [[position]]; float3 at, normal, what, next; };
vertex OnStep step_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], uint id [[vertex_id]]) {
    Corner c = corners[id]; OnStep o; o.at = float3(c.at); o.normal = float3(c.normal); o.what = float3(c.lit); o.next = float3(c.dim); o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
/// Walls with a fringe of grass, and here and there a thread of water that runs down to the next step.
fragment half4 step_earth(OnStep in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], constant RainTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 n = normalize(in.normal); if (!front) n = -n; float t = in.what.y, k = in.what.z, u = in.next.z, time = f.eye_time.w, q = soft(noise, float2(u * 4.6f, k * 7.0f)), q2 = soft(noise, float2(u * 1.3f, k * 5.0f + 3.0f));
    bool runs = abs(fract((u + k * 2.63f) / 6.4f) - 0.5f) * 6.4f <= 0.07f + 0.05f * w.rain.x; half3 a, b, light = color(f.hour.water2), dark = color(f.hour.water), root = color(f.hour.root), root2 = color(f.hour.root2);
    if (in.what.x < 0.5f) {
        half fringe = half(step(0.86f - 0.42f * q - 0.12f * q2, t)), foot = half(step(t, 0.1f + 0.1f * q2)); half3 bank2 = color(w.bank2); a = mix(mix(color(w.bank), root, fringe), bank2, foot); b = mix(mix(bank2, root2, fringe), bank2 * 0.8h, foot);
        if (runs) { half st = half(step(0.52f, soft(noise, float2(u * 26.0f, in.at.y * 2.2f + time * 3.4f)))), foam = half(step(t, 0.12f + 0.1f * soft(noise, float2(u * 30.0f, time * 4.0f)))); a = mix(light, dark, st * 0.45h * (1.0h - foam)); b = mix(light, dark, 0.3h + st * 0.4h * (1.0h - foam)); }
    } else {
        half within = half(step(0.8f, t)); a = mix(mix(color(f.hour.ground), color(f.hour.flash), half(step(0.56f, q2) * 0.7f * (1.0f - 0.8f * f.hour.dim_moon_heat.x))), root, within); b = mix(color(f.hour.ground2), root2, within); if (runs) { a = light; b = dark; }
    }
    return two_tones(f, noise, shade, own, in.at, n, a, b, 0.06f);
}
/// Rings where drops land: one a cell, each time somewhere else in it. s: how large a cell is.
inline float drip(float2 p, float time, float s, float o) {
    float2 q = p / s + o, c = floor(q), u = q - c - 0.5f; float T = time * 0.9f + chance(c + o) * 7.0f, n = floor(T), t = T - n; float2 w = (float2(chance(c + n * 0.31f), chance(c - n * 0.17f)) - 0.5f) * 0.4f;
    return step(abs(length(u - w) - t * 0.3f), 0.035f * (1.0f - t)) * step(chance(c + n * 0.07f), 0.75f);
}
/// Still water: the sky, the wall of the next step, and on the step where somebody is, whoever stands there.
fragment half4 step_water(OnStep in [[stage_in]], constant Frame &f [[buffer(1)]], constant RainTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]], texture2d<float> mirror [[texture(7)]]) {
    float3 p = in.at, v = normalize(p - f.eye_time.xyz), up = float3(0.0f, 1.0f, 0.0f); float2 P = p.xz; float d = length(p - f.eye_time.xyz), graze = ramp(0.42f, 0.05f, -v.y), time = f.eye_time.w, ring = 0.0f; v.y = abs(v.y) + 0.01f; float soften = fwidth(v.y) + 0.002f;
    float push = (step(0.6f, soft(noise, P * float2(1.6f, 4.0f) + 9.0f)) - 0.5f) * 0.008f;
    if (w.rain.x > 0.01f && d < 16.0f) { ring = drip(P, time, 0.34f, 0.0f) + drip(P, time, 0.5f, 3.7f); if (ring > 0.0f) ring *= step(0.02f, rains(f, w, noise, P)) * (1.0f - dry(w, p + float3(0.0f, 0.1f, 0.0f))); }
    push += ring * 0.02f; half3 light = color(f.hour.water2), dark = color(f.hour.water), m = night_moon(f, bands_at(f, normalize(v + float3(push, 0.0f, 0.0f)), soften), normalize(v + float3(push * 2.0f, 0.0f, 0.0f)), 0.003f);
    float to = dot(normalize(v.xz), float2(0.564642f, -0.825336f)), hit = in.next.x / max(to, 0.02f) * v.y / length(v.xz); // what stands on the next step lies in this one
    if (to > 0.02f && hit < in.next.y) m = mix(color(w.bank2), color(w.bank), half(step(hit, in.next.y * 0.9f) * 0.25f)); if (to > 0.02f && hit > in.next.y * 0.93f && hit < in.next.y * 1.08f) m = color(f.hour.ground);
    if (abs(p.y - w.rain.y) < 0.03f) {
        float4 q = w.to_mirror * float4(p + float3(push * 2.2f, 0.0f, 0.0f), 1.0f), g = mirror.sample(once, float2(q.x, -q.y) / q.w * 0.5f + 0.5f, level(0.0f)); m = mix(m, undone(half3(g.xyz / max(g.w, 0.001f))), half(step(0.5f, g.w)));
        for (int i = 0; i < 10; i++) {
            float4 r = w.ring[i]; if (r.z > 2.4f) continue; float l = length(P - r.xy), s = sqrt(r.w), wide = (0.012f + 0.014f * r.w) * (1.0f + d * 0.05f);
            ring = max(ring, max(step(abs(l - r.z * 0.55f * s), wide * (1.0f - r.z / 2.4f)), step(abs(l - r.z * 0.3f * s), wide * 0.7f * max(0.0f, 1.0f - r.z / 1.5f))));
        }
    }
    half3 a = mix(dark, m, half(mix(0.5f, 0.93f, graze))); a = mix(a, light, half(step(0.985f, 1.0f - in.what.y) * 0.6f)); a = mix(a, light, half(min(1.0f, ring) * 0.85f));
    half3 b = mix(mix(a, dark * 0.82h, 0.34h), mix(a, light, half(0.34f - 0.2f * f.hour.dim_moon_heat.x)), half(w.rain.x)); return two_tones(f, noise, shade, own, p, up, a, b, 0.05f);
}

// The valley.

fragment half4 rain_mist(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant RainTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]]) {
    return done(away(f, noise, mix(color(w.mist), color(f.hour.far), half(0.25f * step(0.55f, soft(noise, in.at.xz * float2(0.03f, 0.09f) + f.eye_time.w * 0.01f)))), in.at));
}
/// Three lines of hills, each paler than the one before it, with their feet in the mist.
fragment half4 rain_ridge(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant RainTold &w [[buffer(4)]]) {
    half much = in.mark.x < 0.5f ? 0.46h : in.mark.x < 1.5f ? 0.26h : 0.12h; return done(mix(mix(color(f.hour.far), color(w.top2), much), color(w.mist), half(step(in.at.y, -3.4f + 1.2f * sin(in.at.x * 0.05f)) * 0.6f)));
}

// Leaves. Three rows each: where the stalk meets it, and how large it is; its turn; how far it nods.

struct OnLeaf { float4 position [[position]]; float3 at, normal, rest; float2 u; };
inline float3 turned_by(float4 q, float3 v) { float3 t = 2.0f * cross(q.xyz, v); return v + q.w * t + cross(q.xyz, t); }
inline float3 leaf_at(const device float4 *leaves, uint i, Corner c) { float3 p = float3(c.at); float r = float3(c.lit).x; p.y -= leaves[i * 3 + 2].x * r * r * 0.5f * max(p.z, 0.0f); return turned_by(leaves[i * 3 + 1], p) * leaves[i * 3].w + leaves[i * 3].xyz; }
vertex OnLeaf roof_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *leaves [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    Corner c = corners[id]; OnLeaf o; o.rest = float3(c.at); o.u = float3(c.lit).xy; o.at = leaf_at(leaves, i, c); o.normal = turned_by(leaves[i * 3 + 1], float3(c.normal)); o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
vertex float4 roof_shadow(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *leaves [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) { return f.to_shade * float4(leaf_at(leaves, i, corners[id]), 1.0f); }
/// Veins, the fold, and from below the light that comes through.
fragment half4 roof_leaf(OnLeaf in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], constant RainTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float x = abs(in.rest.x), q = (x * 0.95f - in.rest.z * 0.55f) * 5.2f; half v = half(max(step(x, 0.016f * (1.15f - in.u.x)), step(abs(fract(q) - 0.5f), 0.045f) * step(0.05f, x)) * 0.8f);
    half3 top = color(w.top), top2 = color(w.top2), a = front ? mix(top, color(w.vein), v) : mix(color(w.under), top, v), b = front ? mix(top2, color(w.vein2), v) : mix(color(w.under2), top2, v); return two_tones(f, noise, shade, own, in.at, normalize(in.normal), a, b, front ? 0.1f : -0.15f);
}
fragment half4 leaf_heap(OnThing in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], constant RainTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    half rib = half(step(abs(in.mark.y - 0.5f), 0.012f / max(in.mark.x, 0.1f)) * 0.7f); return two_tones(f, noise, shade, own, in.at, normalize(in.normal), mix(front ? color(w.top) : color(w.under), color(w.vein), rib), mix(front ? color(w.top2) : color(w.under2), color(w.vein2), rib), front ? 0.1f : -0.15f);
}
fragment half4 leaf_stalk(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant RainTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) { return two_tones(f, noise, shade, own, in.at, normalize(in.normal), color(w.stem), color(w.stem2), 0.05f); }

// Grass on the rims, and rice. One row for each plant of rice: where, and how large.

vertex OnSprout rim_corner(const device float4 *shape [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *plants [[buffer(2)]], constant uint &first [[buffer(3)]],
                           texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]], texture2d<float> tracks [[texture(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 plant = plants[first + i]; Ground g = ground_at(f, land, tracks, plant); return sprout(f, noise, g, plant, shape[id], 0.2f * plant.w * (1.0f - 0.75f * g.track.x), 1.15f, false);
}
fragment half4 rim(OnSprout in [[stage_in]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    half low = half(step(in.high, 0.45f)); return sprout_color(f, noise, shade, own, in, mix(color(f.hour.flash), color(f.hour.ground), low), mix(color(f.hour.ground2), color(f.hour.root2), low));
}
struct OnRice { float4 position [[position]]; float3 at; float high; };
vertex OnRice rice_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *plants [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 r = plants[i]; Corner k = corners[id]; float a = r.x * 31.0f + r.z * 17.0f, c = cos(a), s = sin(a); float3 p = float3(k.at) * (r.w * mix(0.25f, 1.0f, ramp(1.0f, 3.2f, length(r.xz - f.eye_time.xz)))); p = float3(p.x * c + p.z * s, p.y, p.z * c - p.x * s);
    OnRice o; o.high = float3(k.lit).x; o.at = bend(f, r.xyz, p, o.high, wind_at(f, r.xz) + finger_at(f, r.xz).xy, 1.2f); o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
fragment half4 rice(OnRice in [[stage_in]], constant Frame &f [[buffer(1)]], constant RainTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    half t = half(step(0.5f, shaded(f, shade, own, in.at, float3(0.0f, 1.0f, 0.0f))) * open_sky(f, noise, in.at.xz + f.sun.xz * (-in.at.y / max(f.sun.y, 0.2f)))), low = half(step(in.high, 0.42f)); return done(away(f, noise, mix(mix(color(w.rice2), color(w.bank2), low), mix(color(w.rice), color(w.bank), low), t), in.at));
}

// Rain: lines, each from the cloud to whatever is below it, and none under a leaf. Where a drop lands, three points jump up. One row of chance each.

struct InRain { float4 position [[position]]; float3 at; };
inline float2 wrapped_round(float2 q, float2 c, float box) { float2 v = q - c + box * 0.5f; return c + v - box * floor(v / box) - box * 0.5f; }
vertex InRain rain_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *lines [[buffer(2)]], constant RainTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 r = lines[i]; float3 c = float3(corners[id].at); float2 q = wrapped_round(r.xy * 15.0f, f.eye_time.xz + normalize(f.ahead.xz) * 6.9f, 15.0f); float g = land.sample(once, q / f.drift_world_fear.z + 0.5f, level(0.0f)).x + 0.05f, d = distance(f.eye_time.xz, q);
    float3 p = float3(q.x, g + fract(r.z - f.eye_time.w * (1.1f + 0.35f * r.w)) * 7.0f, q.y); float ok = step(r.w, rains(f, w, noise, q)) * step(1.9f, d) * (1.0f - dry(w, p + float3(0.0f, 0.1f, 0.0f))), long_ = 0.26f + 0.3f * r.w; float3 side = normalize(f.across.xyz); side.y = 0.0f;
    InRain o; o.at = p + side * c.x * (0.0018f + d * 0.00042f) * ok + float3(0.05f, 1.0f, 0.0f) * c.y * long_ * ok; o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
inline InRain splash_at(constant Frame &f, float3 p, float3 c, float age, float ok) {
    float3 side = normalize(f.across.xyz); side.y = 0.0f; InRain o; o.at = p + side * c.x * 0.035f * (0.4f + age) * ok + float3(0.0f, c.y * 0.075f * sin(3.14f * min(1.0f, age * 1.5f)) * ok, 0.0f); o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
vertex InRain splash_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *lines [[buffer(2)]], constant RainTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 r = lines[i]; float T = f.eye_time.w * (2.2f + r.w) + r.z * 9.0f, n = floor(T); float2 q = f.eye_time.xz + normalize(f.ahead.xz) * 4.6f + (float2(chance(r.xy + n * 0.13f), chance(r.yx + n * 0.17f)) - 0.5f) * 9.0f;
    float3 p = float3(q.x, land.sample(once, q / f.drift_world_fear.z + 0.5f, level(0.0f)).x + 0.068f, q.y); return splash_at(f, p, float3(corners[id].at), T - n, step(r.w * 0.8f, rains(f, w, noise, q)) * (1.0f - dry(w, p)));
}
/// The same on whoever stands in the rain. One row each: where, and 1 and how old it is.
vertex InRain splash_on_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *on [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) { return splash_at(f, on[i].xyz, float3(corners[id].at), on[i].w - 1.0f, 1.0f); }
/// What runs off a leaf, or off somebody. Two rows each: where, and how broad; how long.
vertex InRain drop_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *drops [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 a = drops[i * 2]; InRain o; o.at = a.xyz + float3(corners[id].at) * float3(a.w, drops[i * 2 + 1].x, a.w); o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
fragment half4 rain_line(InRain in [[stage_in]], constant Frame &f [[buffer(1)]], constant RainTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]]) { return done(away(f, noise, color(w.drop), in.at)); }

// Frogs. Three rows each: where, and how full its throat is; its turn; how large it is each way.

inline float3 on_frog(const device float4 *frogs, uint i, Corner c) { float3 p = float3(c.at); if (float3(c.lit).x > 2.5f) p = mix(float3(0.0f, 0.75f, 0.5f), p + float3(0.0f, 0.0f, 0.1f), 0.6f + frogs[i * 3].w * 1.1f); return turned_by(frogs[i * 3 + 1], p * frogs[i * 3 + 2].xyz) + frogs[i * 3].xyz; }
vertex OnLeaf frog_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *frogs [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    Corner c = corners[id]; OnLeaf o; o.rest = float3(c.at); o.u = float3(c.lit).xy; o.at = on_frog(frogs, i, c); o.normal = turned_by(frogs[i * 3 + 1], float3(c.normal) * frogs[i * 3 + 2].xyz); o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
vertex float4 frog_shadow(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *frogs [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) { return f.to_own * float4(on_frog(frogs, i, corners[id]), 1.0f); }
fragment half4 frog(OnLeaf in [[stage_in]], constant Frame &f [[buffer(1)]], constant RainTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    half3 a = color(w.frog), b = color(w.frog2); if (in.u.x > 2.5f) { a = color(f.hour.disc); b = mix(b, a, 0.5h); } else if (in.u.x > 1.5f && in.rest.z > 0.6f) a = b = half3(0.03h, 0.02h, 0.06h);
    float t = tone(f, noise, shade, own, in.at, normalize(in.normal), 0.06f); return done(away(f, noise, night(f, mix(b, a, half(t)), t), in.at));
}
