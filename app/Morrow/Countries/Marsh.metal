// Lantern marsh: its ground, its reeds and moss, leaves on the water, and flowers that open. Countries/Marsh.swift in the core names these functions.
#include "../Kit/Kit.h"

/// `MarshTold` in Countries/Marsh.swift. The water comes first, for `still_water`.
struct MarshTold { Pond pond; float4 petal, petal2, heart, reed, reed2, head; };

/// Wet where it is low, and in patches where it isn't.
fragment half4 marsh_ground(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]], texture2d<float> tracks [[texture(2)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 p = in.at; half s = half(step(0.55f, soft(noise, p.xz * float2(3.0f, 1.1f)))), wet = half(step(p.y, 0.035f + 0.02f * soft(noise, p.xz * 4.0f))), worn = half(step(0.5f, tracks.sample(once, p.xz / f.drift_world_fear.z + 0.5f).y));
    half3 dark = color(f.hour.root2), a = mix(color(f.hour.ground), color(f.hour.root), s), b = mix(color(f.hour.ground2), dark, s);
    wet = max(wet, half(step(0.34f, finger_on(f, p.xz, 1.3f)))); // water comes up where a finger presses
    a = mix(mix(a, dark, wet), dark, worn); b = mix(b, dark * 0.7h, wet);
    return two_tones(f, noise, shade, own, p, normalize(in.normal), a, b, 0.2f);
}
/// Three lines round everything, each marked with its number: reeds, more reeds, and drowned trees.
fragment half4 marsh_ridge(OnThing in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], constant MarshTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 n = normalize(in.normal); if (!front) n = -n;
    half3 reed = color(m.reed), reed2 = color(m.reed2), a = in.mark.x < 0.5f ? mix(reed2, reed, 0.4h) : in.mark.x < 1.5f ? reed : color(f.hour.ground), b = in.mark.x < 1.5f ? reed2 : color(f.hour.ground2);
    return two_tones(f, noise, shade, own, in.at, n, a, b, 0.1f);
}
fragment half4 marsh_pad(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant MarshTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    return two_tones_at_night(f, noise, shade, own, in.at, normalize(in.normal), mix(color(m.reed), color(f.hour.flash), 0.25h), color(m.reed2), 0.0f);
}
fragment half4 marsh_stalk(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant MarshTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    return two_tones_at_night(f, noise, shade, own, in.at, normalize(in.normal), color(m.reed), color(m.reed2), 0.1f);
}

vertex OnSprout marsh_reed_corner(const device float4 *shape [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *plants [[buffer(2)]], constant uint &first [[buffer(3)]],
                                  texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]], texture2d<float> tracks [[texture(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 plant = plants[first + i]; Ground g = ground_at(f, land, tracks, plant);
    return sprout(f, noise, g, plant, shape[id], 1.75f * plant.w * (0.75f + 0.5f * soft(noise, g.q * 0.4f)) * (1.0f - 0.7f * g.track.x), 0.5f, true);
}
fragment half4 marsh_reed(OnSprout in [[stage_in]], constant Frame &f [[buffer(1)]], constant MarshTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    half3 reed = color(m.reed), b = color(m.reed2), a = mix(reed, b, half(step(in.high, 0.3f + 0.2f * in.own_chance)));
    if (in.kind > 1.5f) { b = color(m.head); a = mix(b, reed, 0.25h); }
    a = mix(a, color(f.hour.flash), half(step(0.5f, in.windy * in.high * (0.6f + in.own_chance)) * 0.7f));
    return sprout_color(f, noise, shade, own, in, a, b);
}

vertex OnSprout marsh_moss_corner(const device float4 *shape [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *plants [[buffer(2)]], constant uint &first [[buffer(3)]],
                                  texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]], texture2d<float> tracks [[texture(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 plant = plants[first + i]; Ground g = ground_at(f, land, tracks, plant);
    return sprout(f, noise, g, plant, shape[id], 0.2f * plant.w * (1.0f - 0.7f * g.track.x), 1.15f, false);
}
fragment half4 marsh_moss(OnSprout in [[stage_in]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    half low = half(step(in.high, 0.4f)); half3 g = color(f.hour.ground);
    return sprout_color(f, noise, shade, own, in, mix(mix(g, color(f.hour.flash), 0.22h), g, low), mix(color(f.hour.ground2), color(f.hour.root2), low));
}

// The flowers. Three rows each: where its heart is, and how far it is open; its turn; how large it is, and how much its own lights shine in it. In place of a
// color each corner says how far along its petal it is, in which of the two rings, and which way the petal stands.

struct OnPetal { float4 position [[position]]; float3 at, normal; float2 q; float open [[flat]]; float shines [[flat]]; };
inline OnPetal petal_at(constant Frame &f, Corner c, const device float4 *flowers, uint i) {
    float4 top = flowers[i * 3], turn = flowers[i * 3 + 1], more = flowers[i * 3 + 2]; float3 how = float3(c.lit), p = float3(c.at) * more.x; float open = top.w;
    float a = mix(0.1f, how.y > 0.5f ? 0.72f : 1.32f, open) + 0.03f * sin(f.eye_time.w * 0.9f + how.z * 3.0f) * open + how.x * mix(-0.25f, 0.55f, open), C = cos(a), S = sin(a);
    float3 n = float3(p.x * -1.2f, -S, C); p = float3(p.x * mix(0.62f, 1.0f, open), p.y * C - p.z * S, p.y * S + p.z * C); C = cos(how.z); S = sin(how.z);
    p = float3(p.x * C + p.z * S, p.y, p.z * C - p.x * S); n = float3(n.x * C + n.z * S, n.y, n.z * C - n.x * S);
    float3 t = 2.0f * cross(turn.xyz, p), u = 2.0f * cross(turn.xyz, n); OnPetal o; o.at = top.xyz + p + turn.w * t + cross(turn.xyz, t); o.normal = n + turn.w * u + cross(turn.xyz, u); o.q = how.xy; o.open = open; o.shines = more.y; return o;
}
vertex OnPetal lantern_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *flowers [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    OnPetal o = petal_at(f, corners[id], flowers, i); o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
vertex float4 lantern_shadow(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *flowers [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    return f.to_own * float4(petal_at(f, corners[id], flowers, i).at, 1.0f);
}
/// It keeps its own light: no shadow falls on it, and the night doesn't take its color.
fragment half4 lantern(OnPetal in [[stage_in]], constant Frame &f [[buffer(1)]], constant MarshTold &m [[buffer(4)]]) {
    float3 n = normalize(in.normal); float t = edge(dot(n, f.sun.xyz) + 0.1f), along = in.q.x; half3 b = color(m.petal2), a = mix(color(m.petal), b, half(step(0.93f, along) * 0.5f)), heart = color(m.heart);
    half3 c = mix(b, a, half(max(t, in.shines * step(0.18f, 1.0f - along) * 0.999f))); c = mix(c, heart, half(step(along, 0.2f + 0.06f * in.q.y) * in.open));
    return done(away(f, mix(c, mix(c, heart, 0.3h), half(in.shines * step(along, 0.52f))), in.at));
}
