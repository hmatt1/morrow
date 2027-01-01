// Functions that more than one country draws with. Each is named by a `Way` in the core (Kit/Setting.swift and the countries). What they are handed is at
// the top of Kit.h.
#include "Kit.h"

vertex OnThing thing_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], uint id [[vertex_id]]) {
    Corner c = corners[id]; OnThing o; o.at = float3(c.at); o.normal = float3(c.normal); o.mark = float3(c.lit); o.position = f.to_picture * float4(o.at, 1.0f); return o;
}

// Small lights. Each is a square that faces the lens, with a disc on it that has a rim, like the moon. Two rows: where, and how much it shines; its color, and
// how large it is.

struct InLight { float4 position [[position]]; float2 u; half3 tint [[flat]]; float on [[flat]]; };
vertex InLight light_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *lights [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 a = lights[i * 2], b = lights[i * 2 + 1]; InLight o; o.u = float3(corners[id].at).xy; o.on = a.w; o.tint = color(b); float r = b.w * (0.5f + 0.5f * a.w);
    o.position = f.to_picture * float4(a.xyz + (normalize(f.across.xyz) * o.u.x + normalize(f.upward.xyz) * o.u.y) * r, 1.0f); return o;
}
fragment half4 light(InLight in [[stage_in]]) {
    float r = length(in.u), a = fwidth(r), d = ramp(0.34f + a, 0.34f - a, r), h = ramp(0.98f + a, 0.98f - a, r) * 0.2f;
    return half4(done(mix(in.tint, half3(1.0h, 0.98h, 0.9h), half(d * 0.55f))).xyz, half(in.on * max(d, h)));
}

// What the air carries. Three rows: where, and how large; its turn; its color.

struct InDrift { float4 position [[position]]; float3 at; half3 tint [[flat]]; };
vertex InDrift mote_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *motes [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 a = motes[i * 3], q = motes[i * 3 + 1]; float3 v = float3(corners[id].at), t = 2.0f * cross(q.xyz, v); v += q.w * t + cross(q.xyz, t);
    InDrift o; o.at = a.xyz + v * a.w; o.tint = color(motes[i * 3 + 2]); o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
fragment half4 mote(InDrift in [[stage_in]], constant Frame &f [[buffer(1)]]) { return done(away(f, in.tint, in.at)); }

/// Birds far off. Three rows each: where; its turn; its color, and which one it is.
vertex InDrift flock_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *birds [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 q = birds[i * 3 + 1], c = birds[i * 3 + 2]; float3 v = float3(corners[id].at); v.y += abs(v.x) * (0.55f * sin(f.eye_time.w * (11.0f + c.w) + c.w * 3.0f) + 0.15f); float3 t = 2.0f * cross(q.xyz, v); v += q.w * t + cross(q.xyz, t);
    InDrift o; o.at = birds[i * 3].xyz + v; o.tint = color(c) * 0.42h; o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
fragment half4 flock(InDrift in [[stage_in]]) { return done(in.tint); }

/// A little water that mirrors nothing but the sun. Where its ground is higher than it, it isn't there: it is mixed with what lies there, so give it a
/// `clear` way.
fragment half4 pool_water(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant Pond &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]]) {
    float3 p = in.at, up = float3(0.0f, 1.0f, 0.0f); float time = f.eye_time.w, deep = p.y - land.sample(once, p.xz / f.drift_world_fear.z + 0.5f).x, far = length(p - f.eye_time.xyz);
    float2 q = p.xz - f.wind_moved.xy * 0.5f; float s = soft(noise, q * float2(0.9f, 3.2f)) * 0.6f + soft(noise, q * float2(2.2f, 7.0f) + 5.0f) * 0.4f;
    half3 c = mix(color(f.hour.water), color(f.hour.water2), half(max(step(1.01f - 0.37f * w.wind_clear.x, s), step(deep, 0.02f + 0.012f * sin(time * 1.6f + p.x * 2.0f)))));
    c = mix(c, color(f.hour.disc), half(step(0.975f - 0.03f * s, dot(reflect(normalize(p - f.eye_time.xyz), up), f.sun.xyz)) * step(0.45f, s)));
    return half4(done(away(f, mix(lamps(f, noise, c, p, up), color(w.glow), half(rings_at(w.ring, p.xz, far))), p)).xyz, half(step(0.0f, deep)));
}

/// Still water that mirrors the sky and what stands in it, as a flat and slightly broken picture. The ground hides what of it lies under the land.
fragment half4 still_water(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant Pond &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]], texture2d<float> mirror [[texture(7)]]) {
    float3 p = in.at, up = float3(0.0f, 1.0f, 0.0f), from = normalize(f.eye_time.xyz - p); float time = f.eye_time.w, deep = p.y - land.sample(once, p.xz / f.drift_world_fear.z + 0.5f).x, far = length(p - f.eye_time.xyz), windy = w.wind_clear.x;
    float2 q = p.xz - f.wind_moved.xy * 0.5f; float s = soft(noise, q * float2(0.9f, 3.2f)) * 0.6f + soft(noise, q * float2(2.2f, 7.0f) + 5.0f) * 0.4f;
    float band = step(1.01f - 0.37f * windy, s), shore = step(deep, 0.02f + 0.012f * sin(time * 1.6f + p.x * 2.0f)), ring = 0.0f, push = 0.0f;
    for (int i = 0; i < 10; i++) { // two rings that widen and get thinner, and the mirror trembles there
        float4 R = w.ring[i]; if (R.z > 2.6f || R.w < 0.01f) continue;
        float l = length(p.xz - R.xy), quick = sqrt(R.w), wide = (0.02f + 0.018f * R.w) * (1.0f + far * 0.035f), left = max(0.0f, 1.0f - R.z / 2.6f);
        ring = max(ring, max(step(abs(l - R.z * 0.62f * quick), wide * left), step(abs(l - R.z * 0.36f * quick), wide * 0.7f * max(0.0f, 1.0f - R.z / 1.7f))));
        push += sin((l - R.z * 0.62f) * 22.0f) * exp(-abs(l - R.z * 0.62f) * 6.0f) * left * R.w;
    }
    half3 c = mix(color(f.hour.water), color(f.hour.water2), half(max(band, shore)));
    float3 v = reflect(-from, up); v.y = abs(v.y) + 0.02f; v.x += (step(0.62f, s) - 0.5f) * 0.012f * windy; half3 seen = sky_at(f, normalize(v), fwidth(v.y) + 0.002f, 1.0f);
    float4 m = w.to_mirror * float4(p + float3(0.012f * sin(p.z * 26.0f + time * 1.3f) * min(1.0f, far * 0.1f) + push * 0.02f, 0.0f, 0.0f), 1.0f), g = mirror.sample(once, float2(m.x, -m.y) / m.w * 0.5f + 0.5f, level(0.0f));
    seen = mix(seen, undone(half3(g.xyz / max(g.w, 0.001f))), half(step(0.5f, g.w)));
    c = mix(c, seen, half(w.wind_clear.y * mix(0.2f, 0.72f, ramp(0.5f, 0.05f, from.y)) * (1.0f - band * 0.3f)));
    return done(away(f, mix(lamps(f, noise, c, p, up), color(w.glow), half(ring)), p));
}
