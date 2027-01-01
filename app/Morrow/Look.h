// The look itself, for every shader: two tones and one hard edge between them, one light, shadows, air in steps, one wind. No outline, no
// gradient. The shared half of wild/kit/paint.js, shadow.js and wind.js of the web version.
//
// Positions are float, colors are half: they are light, not what a screen wants, until `done`.
#pragma once
#include <metal_stdlib>
using namespace metal;

// Both structs lie in memory as in Core/Sources/MorrowCore/Frame.swift, where each name is explained. A test compares the two files.
struct Hour {
    float4 sky, high, mid, low, far, cloud, cloud2, disc;
    float4 ground, ground2, root, root2, flash, ridge, ridge2;
    float4 water, water2, veil;
    float4 stone, stone2, crack, ember, gold;
    float4 dim_moon_heat;
};
struct Frame {
    Hour hour;
    float4x4 to_picture, to_shade, to_own;
    float4 eye_time, ahead, across, upward;
    float4 sun;
    float4 air_clouds;
    float4 drift_world_fear;
    float4 seen;
    float4 shade_own;
    float4 band_disc_pale_go;
    float4 center;
    float4 wind, wind_moved;
    float4 gust[3], gust_way[3];
    float4 push[6];
    float4 lamp[6], lamp_color[6];
    float4 prop[6], prop_turn[6];
    float4 ring[10];
    float4 shaft[4], roof;
    float4x4 to_far; float4 far_shade;
    float4 statue, statue2;
    float4 touched, mark[12];
    float4 burst[3], burst_wide;
};
/// A corner of a mesh: `Vertex` in Shapes.swift.
struct Corner { packed_float3 at, normal, lit, dim; };

/// Whether the country has small lights. Without them nobody pays for them.
constant bool has_lamps [[function_constant(0)]];

constexpr sampler wrapped(filter::linear, address::repeat);
constexpr sampler once(filter::linear, address::clamp_to_edge);
constexpr sampler against(filter::linear, address::clamp_to_edge, compare_func::less_equal);

inline half3 color(float4 c) { return half3(c.xyz); }
/// smoothstep that may also fall: a > b is allowed here, and isn't in Metal's own.
inline float ramp(float a, float b, float x) { float t = saturate((x - a) / (b - a)); return t * t * (3.0f - 2.0f * t); }
/// 0 below zero and 1 above, as sharp as one pixel.
inline float edge(float x) { float a = fwidth(x) * 0.75f + 1e-4f; return ramp(-a, a, x); }
/// Chance of a place, 0..1, of whole numbers only: `hash` in Motion.swift comes to the same.
inline float chance(float2 p) {
    uint2 q = uint2(int2(floor(p * 256.0f + 0.5f))) * uint2(1597334677u, 3812015801u);
    uint n = (q.x ^ q.y) * 1597334677u; n ^= n >> 15; n *= 2246822519u;
    return float(n >> 8) / 16777216.0f;
}
/// Smooth noise, 0..1, kept in a picture: asking it costs a tenth of working it out.
inline float soft(texture2d<float> noise, float2 p) { return noise.sample(wrapped, p / 64.0f + 0.5f / 256.0f, level(0.0f)).x; }

/// How far a place is from the nearest shaft of sun, below 0 within one. The edge is cut by leaves: it swells and shrinks with a slow noise, and a few flecks
/// lie beside it.
inline float shaft_at(constant Frame &f, texture2d<float> noise, float2 p) {
    float2 s = normalize(f.sun.xz + 1e-4f); float t = f.eye_time.w, d = 9.0f, n = soft(noise, p * 1.15f + 9.0f + 0.05f * sin(t * 0.35f)) - 0.5f, k = soft(noise, p * 2.1f + 31.0f + 0.08f * sin(t * 0.27f));
    for (int i = 0; i < 4; i++) {
        float4 h = f.shaft[i]; if (h.z <= 0.0f) continue;
        float2 v = p - h.xy; v -= s * dot(v, s) * (1.0f - f.sun.y * 0.9f); float l = length(v); d = min(d, min(l - h.z * (1.0f + n * 0.84f), max(l - h.z * 1.75f, (0.75f - k) * 2.2f)));
    }
    return d;
}
/// Shadows of clouds, as large as fields, going with the wind. Over .56 the sun doesn't come there. Under a roof of leaves it is one endless cloud with holes.
inline float cloudy(constant Frame &f, texture2d<float> noise, float2 p) {
    if (f.shaft[0].w > 0.5f) return 0.56f + clamp(shaft_at(f, noise, p), -1.0f, 1.0f) * 0.3f;
    if (f.air_clouds.w < 0.4f) return 0.0f; // so few that it never comes over .56: most countries have none, and needn't ask
    float2 q = (p - f.drift_world_fear.xy) * 0.028f;
    return soft(noise, q) * 0.68f + soft(noise, q * 2.3f + 7.0f) * 0.32f + f.drift_world_fear.w * 0.12f - (1.0f - f.air_clouds.w);
}
inline float open_sky(constant Frame &f, texture2d<float> noise, float2 p) {
    float n = cloudy(f, noise, p), a = min(fwidth(n), 0.02f) + 1e-4f; return ramp(0.56f + a, 0.56f - a, n);
}
/// 1 in the light of one shadow map, 0 behind something.
inline float lit_in(depth2d<float> map, constant float4x4 &to, float2 r, float3 p, float3 n) {
    float3 q = (to * float4(p + n * r.x * r.y * 2.6f, 1.0f)).xyz; float2 uv = float2(q.x, -q.y) * 0.5f + 0.5f, e = min(uv, 1.0f - uv);
    if (min(e.x, e.y) < 0.01f || q.z > 1.0f) return 1.0f;
    return ramp(0.25f, 0.75f, map.sample_compare(against, uv, q.z - 0.0012f, level(0.0f)));
}
/// The same in the country's shadow. Where it is kept twice, near by the sharp map counts, and further off the wide one, which lies below it in the same
/// texture (1536 and 1024 high) and needs more room between a thing and its own shadow.
inline float lit_by(constant Frame &f, depth2d<float> map, float3 p, float3 n) {
    if (f.far_shade.z < 0.5f) return lit_in(map, f.to_shade, f.shade_own.xy, p, n);
    float3 q = (f.to_shade * float4(p, 1.0f)).xyz; bool near = max(abs(q.x), abs(q.y)) < 0.975f; float2 r = near ? f.shade_own.xy : f.far_shade.xy; p += n * r.x * r.y * 2.6f;
    if (near) q = (f.to_shade * float4(p, 1.0f)).xyz; else q = (f.to_far * float4(p + f.sun.xyz * r.y * 0.006f, 1.0f)).xyz;
    float2 uv = float2(q.x, -q.y) * 0.5f + 0.5f, e = min(uv, 1.0f - uv); if (min(e.x, e.y) < 0.01f || q.z > 1.0f) return 1.0f;
    uv = near ? uv * float2(1.0f, 0.6f) : float2(uv.x * 2.0f / 3.0f, 0.6f + uv.y * 0.4f); return ramp(0.25f, 0.75f, map.sample_compare(against, uv, q.z - 0.0012f, level(0.0f)));
}
inline float shaded(constant Frame &f, depth2d<float> shade, depth2d<float> own, float3 p, float3 n) {
    return min(lit_by(f, shade, p, n), lit_in(own, f.to_own, f.shade_own.zw, p, n));
}
/// 1 in the light, 0 out of it. at: where on the form the edge between the two runs, -1..1.
inline float tone(constant Frame &f, texture2d<float> noise, depth2d<float> shade, depth2d<float> own, float3 p, float3 n, float at) {
    float3 s = f.sun.xyz;
    return edge(dot(n, s) - at) * step(0.5f, shaded(f, shade, own, p, n)) * open_sky(f, noise, p.xz + s.xz * (-p.y / max(s.y, 0.2f)));
}
/// What the night does to something with a color of its own; t is its tone.
inline half3 night(constant Frame &f, half3 c, float t) { return mix(c, c * color(f.hour.veil) * 1.12h, half(f.hour.dim_moon_heat.x * (0.72f + 0.1f * t))); }
/// Small lights: each has a rim, like a circle of paper.
inline half3 lamps(constant Frame &f, half3 c, float3 p, float3 n) {
    if (!has_lamps) return c;
    float px = length(p - f.eye_time.xyz) * 0.0006f;
    for (int i = 0; i < 6; i++) {
        float4 l = f.lamp[i]; float3 v = l.xyz - p; float d = dot(v, v); if (d > l.w * l.w || l.w <= 0.0f) continue;
        d = sqrt(d); half3 tint = color(f.lamp_color[i]);
        float k = ramp(0.0f, px * 2.0f, l.w - d) * ramp(-0.02f, 0.02f, dot(n, v) / d + 0.15f);
        c = mix(c, c * 1.4h + tint * (0.025h + 0.3h * dot(c, half3(0.33h))), half(k * 0.75f));
        k *= ramp(-px, px, 0.55f * l.w - d); c = mix(c, c * 1.15h + tint * 0.1h, half(k * 0.8f));
    }
    return c;
}
/// The same where their light lies on the ground like something spilled, and not as a round disc: countries that say so have a 1 beside the color.
inline half3 lamps(constant Frame &f, texture2d<float> noise, half3 c, float3 p, float3 n) {
    if (!has_lamps) return c;
    if (f.lamp_color[0].w < 0.5f) return lamps(f, c, p, n);
    float px = length(p - f.eye_time.xyz) * 0.0006f;
    for (int i = 0; i < 6; i++) {
        float4 l = f.lamp[i]; float3 v = l.xyz - p; float d = dot(v, v); if (d > l.w * l.w || l.w <= 0.0f) continue;
        d = sqrt(d); half3 tint = color(f.lamp_color[i]); float s = soft(noise, p.xz * 1.5f + l.xz * 3.0f) * 0.62f + soft(noise, p.xz * 4.1f - l.xz) * 0.38f; d *= 1.0f + 0.95f * (1.0f - s) * ramp(0.12f, 0.5f, d / l.w);
        float k = ramp(0.0f, px * 2.0f, l.w - d) * ramp(-0.02f, 0.02f, dot(n, v) / d + 0.15f);
        c = mix(c, c * 1.4h + tint * (0.025h + 0.3h * dot(c, half3(0.33h))), half(k * 0.75f));
        k *= ramp(-px, px, 0.55f * l.w - d); c = mix(c, c * 1.15h + tint * 0.1h, half(k * 0.8f));
    }
    return c;
}
/// What is far goes toward one color, in steps, so that hill stands behind hill.
inline half3 away(constant Frame &f, half3 c, float3 p) {
    float4 a = f.air_clouds; float k = 1.0f - exp(-max(length(p - f.eye_time.xyz) - a.x, 0.0f) * a.y);
    return mix(c, color(f.hour.far), half(floor(k * a.z + 0.5f) / a.z * 0.94f));
}
/// What is far off under a roof of leaves, for a way there: the color of leaves the higher one looks, in two steps with a cut edge.
inline float fringe(texture2d<float> noise, float2 d, float a, float n, float s) { return 0.1f * soft(noise, d * 6.0f + s) + (0.02f + 0.05f * chance(float2(floor(a * n), s))) * pow(1.0f - abs(fract(a * n) * 2.0f - 1.0f), 1.35f); }
inline half3 roof(constant Frame &f, texture2d<float> noise, float3 v) {
    float l = length(v.xz), e = v.y / l, a = atan2(v.x, v.z) / 6.28318f; float2 d = v.xz / l; half3 far = color(f.hour.far), leaves = color(f.roof);
    return mix(mix(far, mix(far, leaves, 0.5h), half(edge(e + fringe(noise, d, a, 150.0f, 3.0f) - 0.235f))), leaves, half(edge(e + fringe(noise, d, a, 104.0f, 11.0f) - 0.33f)));
}
/// `away`, and under such a roof toward that.
inline half3 away(constant Frame &f, texture2d<float> noise, half3 c, float3 p) {
    if (f.roof.w < 0.5f) return away(f, c, p);
    float4 a = f.air_clouds; float3 v = p - f.eye_time.xyz; float k = 1.0f - exp(-max(length(v) - a.x, 0.0f) * a.y); return mix(c, roof(f, noise, v), half(floor(k * a.z + 0.5f) / a.z * 0.94f));
}
/// From light to what a screen wants. The picture is bgra8Unorm, without _srgb, so that edges mix as they do in the web version.
inline half4 done(half3 c) { return half4(mix(c * 12.92h, 1.055h * pow(max(c, half3(0.0h)), half3(1.0h / 2.4h)) - 0.055h, step(half3(0.0031308h), c)), 1.0h); }

/// The wind at a place: what `Wind.at` in Swift says, too.
inline float2 wind_at(constant Frame &f, float2 p) {
    float2 q = (p - f.wind_moved.xy) * f.wind.w, i = floor(q), u = q - i; u = u * u * (3.0f - 2.0f * u);
    float n = mix(mix(chance(i), chance(i + float2(1.0f, 0.0f)), u.x), mix(chance(i + float2(0.0f, 1.0f)), chance(i + float2(1.0f, 1.0f)), u.x), u.y);
    float2 w = f.wind.xy * f.wind.z * (0.35f + 1.3f * n * n);
    for (int k = 0; k < 3; k++) {
        float4 g = f.gust[k]; if (g.w <= 0.0f) continue;
        float2 v = p - g.xy, d = f.gust_way[k].xy; float a = dot(v, d), s = (a - g.z) / 2.6f, o = dot(v, float2(-d.y, d.x)) / (3.0f + a * 0.25f);
        w += d * g.w * exp(-s * s * (s > 0.0f ? 3.0f : 0.35f)) * exp(-o * o) * step(-2.0f, a);
    }
    return w;
}
/// How a finger bends what grows at a place, as a wind would: it parts along the finger's way, and a ring runs outward from where that came down, behind which it
/// springs back. Kit/Finger.swift says where. The third number: how much of it is pressed flat, 0 to 1.
inline float3 finger_at(constant Frame &f, float2 p) {
    float2 w = float2(0.0f), c = p - f.touched.xy; if (dot(c, c) >= f.touched.z * f.touched.z) return float3(0.0f);
    float most = 0.0f, flat_ = 0.0f;
    for (int i = 0; i < 12; i++) {
        float4 m = f.mark[i]; if (m.z == 0.0f) break;
        float2 v = p - m.xy; float s = m.w, wide = abs(m.z);
        if (i > 0 && m.z > 0.0f) { float2 d = f.mark[i - 1].xy - m.xy; float k = saturate(dot(v, d) / max(dot(d, d), 1e-6f)); v -= d * k; s = mix(s, f.mark[i - 1].w, k); }
        float l = length(v), q = s * ramp(wide * 1.5f, wide * 0.5f, l); if (abs(q) > abs(most)) { most = q; w = v / max(l, 1e-4f) * q * 2.1f; }; flat_ = max(flat_, s * ramp(wide * 1.15f, wide * 0.55f, l));
    }
    for (int i = 0; i < 3; i++) {
        float4 b = f.burst[i]; if (b.w <= 0.0f) continue;
        float2 v = p - b.xy; float l = length(v), q = (l - b.z) / f.burst_wide[i]; w += v / max(l, 1e-4f) * b.w * (exp(-q * q * (q > 0.0f ? 2.5f : 1.0f)) - 0.4f * exp(-(q + 2.1f) * (q + 2.1f)));
    }
    return float3(w, flat_);
}
/// How much a finger lies on the ground itself at a place, 0 to 1. wide: how much further than its own width.
inline float finger_on(constant Frame &f, float2 p, float wide) {
    float2 c = p - f.touched.xy; float k = 0.0f; if (dot(c, c) >= f.touched.z * f.touched.z) return k;
    for (int i = 0; i < 12; i++) {
        float4 m = f.mark[i]; if (m.z == 0.0f) break;
        float2 v = p - m.xy; float s = m.w; if (i > 0 && m.z > 0.0f) { float2 d = f.mark[i - 1].xy - m.xy; float t = saturate(dot(v, d) / max(dot(d, d), 1e-6f)); v -= d * t; s = mix(s, f.mark[i - 1].w, t); }
        k = max(k, s * ramp(abs(m.z) * wide, 0.0f, length(v)));
    }
    return k;
}
/// Bends a plant. p: a point of it from its root, h 0..1 how high on it that is, w the wind at its root, give how soft it is.
inline float3 bend(constant Frame &f, float3 root, float3 p, float h, float2 w, float give) {
    // A light wind bends it as in the web version. That makes a blade longer the more it bends, and breaks it at one joint in a gust. So a
    // strong one bends it along an arc: as long as before, turned a little more at every joint, and never into the ground.
    float r = chance(root.xz) * 6.28f, t = f.wind_moved.z;
    float2 sway = (w * (1.0f + 0.22f * sin(t * (3.2f + r * 0.3f) + r)) + float2(sin(t * 1.7f + r), cos(t * 1.3f + r * 1.7f)) * 0.035f) * give, aside = float2(0.0f);
    for (int i = 0; i < 6; i++) {
        float4 q = f.push[i]; if (q.w <= 0.0f) continue;
        float3 v = root + p - q.xyz; v.y *= 0.6f; float l = length(v);
        if (l < q.w * 1.6f) { float k = 1.0f - l / (q.w * 1.6f); aside += normalize(v.xz + 1e-3f) * k * k * q.w * 1.5f * min(1.0f, give * 1.4f) * ramp(0.0f, 0.35f, h); }
    }
    float len = length(p) + 1e-4f; float2 d = sway * h * h + aside; float3 light = p + float3(d.x, 0.0f, d.y) * len;
    light.y -= dot(d, d) * len * 0.42f * h;
    float2 all = sway + aside; float much = length(all), strong = ramp(0.5f, 0.9f, much); if (strong <= 0.0f) return root + light;
    // Where a point of an arc lies, seen from its root: turned by half of what the arc has turned until there, and nearer by sin(a) / a.
    float3 up = p / len, lying = normalize(float3(all.x / much, 0.1f, all.y / much)); float between = acos(clamp(dot(up, lying), -1.0f, 1.0f));
    float a = min(0.95f * (1.0f - exp(-2.06f * much)) * h, between), s = max(sin(between), 1e-3f);
    float3 arc = (up * sin(between - a) + lying * sin(a)) * (len / s * (a > 1e-3f ? sin(a) / a : 1.0f));
    return root + mix(light, arc, strong);
}
