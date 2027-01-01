// Red canyon: stone in bands, along which voices run, the ledge, the river far below, hard plants and a tree. Countries/Canyon.swift in the core names these
// functions. The pool is `pool_water` in Kit.metal.
#include "../Kit/Kit.h"

/// `CanyonTold` in Countries/Canyon.swift, where each name is explained. The water comes first, for `pool_water`.
struct CanyonTold { Pond pond; float4 voice[4], much; float4 rock, rock2, pale, pale2, deep, deep2, leaf, leaf2, sound; };

/// 1 where a voice is just going by, 2 if it is the third one's. Each band carries it a little faster or slower than the next. wide: how long a word may get.
inline float heard(constant CanyonTold &m, float3 p, float band, float wide) {
    float s = 0.0f, late = chance(float2(band, 3.0f)) - 0.5f;
    for (int i = 0; i < 4; i++) {
        float much = m.much[i]; if (much <= 0.0f) continue;
        float R = m.voice[i].w, r = distance(p, m.voice[i].xyz) + late * (0.7f + 0.09f * R), w = min(0.5f + 0.07f * R, wide), k = min(much, 1.0f), q = R - r;
        s = max(s, (step(0.0f, q) * step(q, w * k) + step(w * 1.7f, q) * step(q, w * (1.7f + 0.5f * k))) * (much > 1.1f ? 2.0f : 1.0f));
    }
    return s;
}

/// In place of a color: which kind of stone, whether one could stand on it, and whether it is the tower's foot.
fragment half4 canyon_rock(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant CanyonTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 p = in.at; half3 a, b, deep = color(m.deep), deep2 = color(m.deep2); float y = p.y + 0.1f * sin(p.x * 0.23f + p.z * 0.17f), far = length(p - f.eye_time.xyz);
    if (in.mark.x > 1.5f) { a = deep; b = deep2; } else if (in.mark.x > 0.5f) { a = color(m.pale); b = color(m.pale2); } else { a = color(m.rock); b = color(m.rock2); }
    if (in.mark.y > 0.5f) { a = color(f.hour.ground); b = color(f.hour.ground2); } else { half seam = far <= 60.0f ? half(step(0.74f, soft(noise, float2(y * 2.3f + 11.0f, 2.5f)))) : 0.0h; a = mix(a, deep, seam * 0.55h); b = mix(b, deep2, seam * 0.6h); }
    float band = floor(y * 1.9f), groove = fract(y * 1.9f), s = heard(m, p, band, 6.0f); half3 sound = mix(color(m.sound), color(f.hour.water2), half(step(1.5f, s)));
    half k = half(min(s, 1.0f) * step(0.3f, groove) * step(groove, 0.3f + 0.34f * (0.5f + chance(float2(band, 9.0f))))); a = mix(a, sound, k); b = mix(b, sound, k * 0.8h);
    return two_tones(f, noise, shade, own, p, normalize(in.normal), a, b, 0.06f);
}
/// The tower, built round 0. One row: where it stands, and how much higher than it was built. Its foot stays on the floor.
vertex OnThing canyon_tower_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *tower [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    Corner c = corners[id]; OnThing o; o.mark = float3(c.lit); o.at = float3(c.at) + tower[i].xyz * float3(1.0f, 1.0f - o.mark.z, 1.0f); o.normal = float3(c.normal); o.position = f.to_picture * float4(o.at, 1.0f); return o;
}

fragment half4 canyon_ledge(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant CanyonTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], texture2d<float> tracks [[texture(2)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 p = in.at; half s = half(step(0.64f, soft(noise, p.xz * float2(0.55f, 0.2f) + 4.0f))), pressed = half(step(0.3f, tracks.sample(once, p.xz / f.drift_world_fear.z + 0.5f).x)), wet = p.y <= 0.01f ? half(step(p.y, -0.02f + 0.03f * soft(noise, p.xz * 4.0f))) * 0.6h : 0.0h;
    half3 dark = color(f.hour.root2), a = mix(color(f.hour.ground), color(f.hour.root), s), b = mix(color(f.hour.ground2), dark, s); a = mix(a, color(m.pale2), pressed * 0.55h); b = mix(b, dark, pressed); a = mix(a, color(m.deep), wet); b = mix(b, color(m.deep2), wet);
    float h = heard(m, p, 1.0f, 0.4f); half3 sound = mix(color(m.sound), color(f.hour.water2), half(step(1.5f, h))); half k = half(min(h, 1.0f)); a = mix(a, sound, k * 0.7h); b = mix(b, sound, k * 0.4h);
    return two_tones(f, noise, shade, own, p, normalize(in.normal), a, b, mix(0.3f, 0.03f, f.hour.dim_moon_heat.x));
}

/// Marked: the sand by the river, and what lies round it.
fragment half4 canyon_floor(OnThing in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 n = normalize(in.normal); if (!front) n = -n; half s = half(step(0.5f, in.mark.x));
    return two_tones(f, noise, shade, own, in.at, n, mix(color(f.hour.root), color(f.hour.ground), s), mix(color(f.hour.root2), color(f.hour.ground2), s), 0.12f);
}
/// The air hides less of the river than of the stone: water has a light of its own.
fragment half4 canyon_river(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]]) {
    float3 p = in.at; half3 c = mix(color(f.hour.water), color(f.hour.water2), half(step(0.72f, soft(noise, float2(p.x * 1.5f + 3.0f * sin(p.z * 0.09f), p.z * 0.08f + f.eye_time.w * 0.22f))))); return done(mix(away(f, c, p), c, 0.62h));
}
fragment half4 canyon_tables(OnThing in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], constant CanyonTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 n = normalize(in.normal); if (!front) n = -n; return two_tones(f, noise, shade, own, in.at, n, color(m.rock), color(m.rock2), 0.1f);
}

fragment half4 canyon_leaf(OnThing in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], constant CanyonTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 n = normalize(in.normal); if (!front) n = -n; return two_tones_at_night(f, noise, shade, own, in.at, n, color(m.leaf), color(m.leaf2), 0.05f);
}
fragment half4 canyon_bough(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant CanyonTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    return two_tones_at_night(f, noise, shade, own, in.at, normalize(in.normal), color(m.deep2), mix(color(m.deep2), color(f.hour.root2), 0.4h) * 0.7h, 0.1f);
}
/// Leaves: heaps of them, moving a little.
inline float3 leaves_at(constant Frame &f, Corner c) {
    float3 p = float3(c.at), q = p * 5.0f; p += float3(c.normal) * 0.05f * sin(q.x * 2.1f + q.z) * sin(q.y * 2.9f + q.x); p.y += 0.02f * sin(f.eye_time.w * 1.3f + p.x * 2.0f); return p;
}
vertex OnThing canyon_crown_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], uint id [[vertex_id]]) {
    Corner c = corners[id]; OnThing o; o.at = leaves_at(f, c); o.normal = float3(c.normal); o.mark = float3(0.0f); o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
vertex float4 canyon_crown_shadow(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], uint id [[vertex_id]]) { return f.to_shade * float4(leaves_at(f, corners[id]), 1.0f); }
fragment half4 canyon_crown(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant CanyonTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    return two_tones_at_night(f, noise, shade, own, in.at, normalize(in.normal), color(m.leaf), color(m.leaf2), 0.1f);
}

vertex OnSprout canyon_grass_corner(const device float4 *shape [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *plants [[buffer(2)]], constant uint &first [[buffer(3)]],
                                    texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]], texture2d<float> tracks [[texture(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 plant = plants[first + i]; Ground g = ground_at(f, land, tracks, plant); return sprout(f, noise, g, plant, shape[id], 0.24f * plant.w * (1.0f - 0.7f * g.track.x), 1.15f, false);
}
fragment half4 canyon_grass(OnSprout in [[stage_in]], constant Frame &f [[buffer(1)]], constant CanyonTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    half low = half(step(in.high, 0.45f)); return sprout_color(f, noise, shade, own, in, mix(color(f.hour.flash), color(f.hour.root), low), mix(color(m.pale2), color(f.hour.root2), low));
}
