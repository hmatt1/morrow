// What is there in every country: small things and small animals, all of them with one shader that knows joints, and rain and snow. Kit/Cut.swift in the core says
// what each corner is told, Kit/There.swift and Kit/Weather.swift what each of them is.
#include "Kit.h"

/// Weather.told and There.tell write this. Five pairs of tones for each of eight sets: in the light, and out of it. Their last number: 1 keeps its own light, 0.3 is a
/// color of the country's, which has the night in it already.
struct ThereTold { float4 fall_snow, gone_much, middle_time, ends_thick_long, stroke, flake, tone[80]; };

struct OnGuest { float4 position [[position]]; float3 at, normal; float tone [[flat]]; };
inline float3 about(float3 p, float3 axis, float a) { float c = cos(a), s = sin(a); return p * c + cross(axis, p) * s + axis * (dot(axis, p) * (1.0f - c)); }
inline float3 quat(float4 q, float3 v) { float3 t = 2.0f * cross(q.xyz, v); return v + q.w * t + cross(q.xyz, t); }

/// Four rows each: where and how large; its turn; its joints; which set of tones. A corner says which pair of them it has, how much it takes of its joint and
/// which one that is (`Joint` in Cut.swift), and where its hinge is.
inline OnGuest guest_at(const device Corner *corners, const device float4 *guests, uint id, uint i) {
    Corner c = corners[id]; float4 at = guests[i * 4], turn = guests[i * 4 + 1], move = guests[i * 4 + 2], more = guests[i * 4 + 3]; float3 p = float3(c.at), n = float3(c.normal), how = float3(c.lit), hinge = float3(c.dim);
    if (how.z > 0.5f && how.z < 4.5f) {
        float a = how.y * (how.z < 1.5f ? move.x : how.z < 2.5f ? move.y : how.z < 3.5f ? move.z : move.w); float3 axis = how.z < 1.5f ? float3(0.0f, 0.0f, 1.0f) : how.z < 2.5f ? float3(0.0f, 1.0f, 0.0f) : how.z < 3.5f ? float3(1.0f, 0.0f, 0.0f) : normalize(float3(hinge.z, 0.0f, -hinge.x) + float3(1e-5f, 0.0f, 0.0f));
        p = hinge + about(p - hinge, axis, a); n = about(n, axis, a);
    } else if (how.z > 4.5f) { float there = ramp(how.y, how.y + 0.15f, move.x); p = hinge + (p - hinge) * (how.z < 5.5f ? there : 1.0f - there); }
    OnGuest o; o.at = at.xyz + quat(turn, p * at.w); o.normal = quat(turn, n); o.tone = (more.x * 5.0f + how.x) * 2.0f; return o;
}
vertex OnGuest there_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *guests [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) { OnGuest o = guest_at(corners, guests, id, i); o.position = f.to_picture * float4(o.at, 1.0f); return o; }
vertex float4 there_shadow(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *guests [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) { return f.to_own * float4(guest_at(corners, guests, id, i).at, 1.0f); }
fragment half4 there_paper(OnGuest in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], constant ThereTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    int k = int(in.tone + 0.5f); if (k >= 70) return done(color(m.stroke)); // what the weather drops, and rings on water
    float4 lit = m.tone[k]; half3 a = color(lit), b = color(m.tone[k + 1]); if (lit.w > 0.9f) return done(away(f, a, in.at));
    float3 n = normalize(in.normal); if (!front) n = -n; return lit.w > 0.2f ? two_tones(f, noise, shade, own, in.at, n, a, b, 0.1f) : two_tones_at_night(f, noise, shade, own, in.at, n, a, b, 0.1f);
}

// Strokes and flakes. Each has four chances of its own, and falls in a box that goes along with the picture.

struct OnFall { float4 position [[position]]; };
inline float3 falling(constant ThereTold &m, float3 own, float pace) {
    float3 box = float3(13.0f, 8.0f, 13.0f), o = own * box + m.gone_much.xyz * (0.85f + 0.3f * pace) - m.middle_time.xyz + box * 0.5f; return o - box * floor(o / box) + m.middle_time.xyz - box * 0.5f;
}
/// How much of it is still there so far over the ground: in some countries it doesn't get down.
inline float still_there(constant Frame &f, constant ThereTold &m, texture2d<float> land, float3 p) { float e = m.ends_thick_long.x; return e <= 0.0f ? 1.0f : ramp(e * 0.6f, e * 1.9f, p.y - land.sample(once, p.xz / f.drift_world_fear.z + 0.5f, level(0.0f)).x); }
vertex OnFall there_rain_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], constant ThereTold &m [[buffer(4)]], texture2d<float> land [[texture(1)]], uint id [[vertex_id]]) {
    Corner c = corners[id]; float3 own = float3(c.lit), more = float3(c.dim), at = float3(c.at), o = falling(m, own, more.x), d = m.fall_snow.xyz, e = f.eye_time.xyz - o; float l = length(e), on = step(2.2f, l) * step(more.y, m.gone_much.w - 1e-4f); on *= still_there(f, m, land, o);
    float3 side = normalize(cross(d, e)); float3 p = o - d * at.y * (0.3f + 0.3f * more.x) * m.ends_thick_long.z * on + side * at.x * (0.0035f + 0.0011f * l) * m.ends_thick_long.y * on; OnFall q; q.position = f.to_picture * float4(p, 1.0f); return q;
}
fragment half4 there_rain(OnFall in [[stage_in]], constant ThereTold &m [[buffer(4)]]) { return done(color(m.stroke)); }
vertex OnFall there_flake_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], constant ThereTold &m [[buffer(4)]], texture2d<float> land [[texture(1)]], uint id [[vertex_id]]) {
    Corner c = corners[id]; float3 own = float3(c.lit), more = float3(c.dim), at = float3(c.at), o = falling(m, own, more.x); float time = m.middle_time.w; o.x += 0.22f * sin(time * (0.8f + more.x) + own.x * 20.0f); o.z += 0.22f * cos(time * (0.7f + more.x) + own.y * 20.0f);
    float r = (0.015f + 0.022f * more.x * more.x) * ramp(1.4f, 3.4f, dot(o - f.eye_time.xyz, f.ahead.xyz)) * step(more.y, m.gone_much.w - 1e-4f) * still_there(f, m, land, o);
    OnFall q; q.position = f.to_picture * float4(o + (normalize(f.across.xyz) * at.x + normalize(f.upward.xyz) * at.y) * r, 1.0f); return q;
}
fragment half4 there_flake(OnFall in [[stage_in]], constant ThereTold &m [[buffer(4)]]) { return done(color(m.flake)); }
