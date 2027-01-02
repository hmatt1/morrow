// Snow country: ground with everybody's line in it, a frozen river, firs, mountains, breath, flakes, and lights in the sky at night. Countries/Snow.swift in the
// core names these functions.
#include "../Kit/Kit.h"

/// `SnowTold` in Countries/Snow.swift, where each name is explained.
struct SnowTold {
    float4 print, fir, fir2, bark, bark2, rock, rock2, ice, ice2, crack, peak, peak2;
    float4 straw, straw2, puff, puff2, flake, song, lit, lit2, lit3;
    float4 sheet, lights, hand, edge;
    float4 ring[10];
};

/// Snow with drifts, and prints that have a lit rim and a blue floor. Where the river runs it is ice, with snow blown over it and cracks.
fragment half4 snow_ground(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant SnowTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]], texture2d<float> sheet [[texture(8)]]) {
    float3 p = in.at, n = normalize(in.normal); float2 P = p.xz; float d = length(p - f.eye_time.xyz), lod = sheet_level(w.sheet, P), at = w.edge.x; half3 a = color(f.hour.ground), b = color(f.hour.ground2), deep = color(w.print);
    float middle = 0.5f + 2.3f * cos(p.z * 0.21f - 0.1f) * exp(-max(0.0f, -p.z - 14.0f) * 0.02f), half_wide = 1.15f + 0.3f * sin(p.z * 0.5f) + max(0.0f, -p.z - 6.0f) * 0.03f, off = abs(p.x - middle) - half_wide + 0.1f * sin(p.z * 2.3f) + 0.05f * sin(p.z * 6.1f + p.x);
    at += step(0.7f, soft(noise, P * float2(0.34f, 1.9f) + 7.0f) * 0.75f + soft(noise, P * float2(1.1f, 4.0f) + 3.0f) * 0.25f) * step(d, 30.0f) * 0.3f;
    if (off < 0.0f) {
        half drift = half(step(0.58f, soft(noise, P * float2(0.9f, 0.42f) + 11.0f) * 0.7f + soft(noise, P * float2(2.6f, 1.2f)) * 0.3f));
        float cracks = min(abs(soft(noise, P * float2(1.3f, 0.8f) + 4.0f) - 0.5f), abs(soft(noise, P * float2(0.7f, 1.9f) + 31.0f) - 0.5f)); half line = half(step(cracks, 0.004f + d * 0.0009f) * step(d, 22.0f) * step(off, -0.12f)) * (1.0h - drift);
        half3 ice = color(w.ice), ice2 = color(w.ice2), crack = color(w.crack); at = 0.1f; n = float3(0.0f, 1.0f, 0.0f);
        a = mix(mix(ice, a, drift), crack, line); b = mix(mix(ice2, b, drift), mix(ice2, crack, 0.5h), line); if (off > -0.07f) { a = ice2; b = color(f.hour.water); }
    }
    if (d < 24.0f) {
        float2 s = f.sun.xz / max(f.sun.y, 0.2f) * 0.032f; float in_ = pressed(sheet, w.sheet, P, lod), rim = pressed(sheet, w.sheet, P + s, lod), after = pressed(sheet, w.sheet, P - s * 0.9f, lod);
        if (in_ >= 0.3f) { at = 2.0f; b = rim < 0.3f || off < 0.0f ? deep : mix(color(f.hour.ground2), deep, 0.55h); } else if (after > 0.3f) at = -1.0f;
    }
    // Somebody has been answered, and the snow round them has the light of it.
    a = mix(a, half3(0.86h, 0.98h, 0.9h), half(step(length((P - f.seen.xy) * float2(1.0f, 0.8f)), w.lights.y * 26.0f) * w.lights.z * step(0.0f, off) * 0.42f));
    return two_tones(f, noise, shade, own, p, n, a, b, at);
}

/// All that stands here, by one rule: snow lies on what looks up. mark: white is snow, black is fir, red is bark, blue is stone.
fragment half4 snow_thing(OnThing in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], constant SnowTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 n = normalize(in.normal), m = in.mark; if (!front) n = -n; half3 a = color(w.fir), b = color(w.fir2);
    if (m.y > 0.5f || (m.x <= 0.5f && m.z > 0.5f && n.y > 0.5f)) { a = color(f.hour.ground); b = color(f.hour.ground2); } else if (m.x > 0.5f) { a = color(w.bark); b = color(w.bark2); } else if (m.z > 0.5f) { a = color(w.rock); b = color(w.rock2); }
    return two_tones(f, noise, shade, own, in.at, n, a, b, 0.1f);
}
fragment half4 snow_peak(OnThing in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], constant SnowTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 n = normalize(in.normal); if (!front) n = -n; return two_tones(f, noise, shade, own, in.at, n, color(w.peak) * 1.16h, color(w.peak2), 0.34f);
}

// Shadows of what stands too far off to be in a shadow map: for each fir a pointed shape, laid over the land. One row each: x, z, how tall, how broad.

struct OnSnow { float4 position [[position]]; float3 at; };
vertex OnSnow long_shadow_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *firs [[buffer(2)]], texture2d<float> land [[texture(1)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 a = firs[i]; float3 c = float3(corners[id].at); float2 d = -normalize(f.sun.xz), s = float2(-d.y, d.x), q = a.xy + d * (c.y * min(a.z * length(f.sun.xz) / max(f.sun.y, 0.1f), 26.0f)) + s * c.x * a.w;
    OnSnow o; o.at = float3(q.x, land.sample(once, q / f.drift_world_fear.z + 0.5f, level(0.0f)).x, q.y); o.at.y += 0.02f + length(o.at - f.eye_time.xyz) * 0.0035f;
    o.position = f.to_picture * float4(o.at + (f.eye_time.xyz - o.at) * 0.012f, 1.0f); return o; // a little nearer, so that it lies on the land and not in it
}
fragment half4 long_shadow(OnSnow in [[stage_in]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]]) {
    float3 q = (f.to_shade * float4(in.at, 1.0f)).xyz; float2 uv = float2(q.x, -q.y) * 0.5f + 0.5f, e = min(uv, 1.0f - uv); return half4(done(away(f, noise, color(f.hour.ground2), in.at)).xyz, half(step(min(e.x, e.y), 0.012f)));
}

/// Water that hasn't frozen, round and black, with a rim.
fragment half4 snow_well(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant SnowTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]]) {
    float3 p = in.at; float deep = p.y - land.sample(once, p.xz / f.drift_world_fear.z + 0.5f).x; float2 q = p.xz - f.wind_moved.xy * 0.5f; float s = soft(noise, q * float2(0.9f, 3.2f)) * 0.6f + soft(noise, q * float2(2.2f, 7.0f) + 5.0f) * 0.4f; half3 light = color(f.hour.water2);
    half3 c = mix(color(f.hour.water), light, half(max(step(0.936f, s), step(deep, 0.02f + 0.012f * sin(f.eye_time.w * 1.6f + p.x * 2.0f))))); c = mix(c, color(f.hour.disc), half(step(0.975f - 0.03f * s, dot(reflect(normalize(p - f.eye_time.xyz), float3(0.0f, 1.0f, 0.0f)), f.sun.xyz)) * step(0.45f, s)));
    return done(away(f, noise, mix(c, light, half(rings_at(w.ring, p.xz, length(p - f.eye_time.xyz)))), p));
}

vertex OnSprout straw_corner(const device float4 *shape [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *plants [[buffer(2)]], constant uint &first [[buffer(3)]],
                             texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]], texture2d<float> tracks [[texture(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 plant = plants[first + i]; return sprout(f, noise, ground_at(f, land, tracks, plant), plant, shape[id], 0.5f * plant.w, 0.8f, false);
}
fragment half4 straw(OnSprout in [[stage_in]], constant Frame &f [[buffer(1)]], constant SnowTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    return sprout_color(f, noise, shade, own, in, mix(color(w.straw), color(f.hour.flash), half(step(0.8f, in.high))), color(w.straw2));
}

// Breath: small clouds cut from paper, each eaten by the air from one side. Two rows each: where, and how large; how old (0 to 1), how much it is song, and from
// which side it goes. And flakes, one row each. Both are squares that face the lens, and clear where there is nothing, so nothing here needs discard.

struct InBreath { float4 position [[position]]; float2 u; float3 at [[flat]]; float3 how [[flat]]; };
inline float4 facing(constant Frame &f, float3 at, float2 u, float r) { return f.to_picture * float4(at + (normalize(f.across.xyz) * u.x + normalize(f.upward.xyz) * u.y) * r, 1.0f); }
vertex InBreath breath_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *puffs [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 a = puffs[i * 2]; InBreath o; o.u = float3(corners[id].at).xy; o.at = a.xyz; o.how = puffs[i * 2 + 1].xyz; o.position = facing(f, a.xyz, o.u, a.w); return o;
}
fragment half4 breath(InBreath in [[stage_in]], constant Frame &f [[buffer(1)]], constant SnowTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]]) {
    float2 u = in.u; float gone = ramp(0.25f, 1.0f, in.how.x) * 1.15f; half there = half(step(length(u), 1.0f) * step(gone, length(u - float2(cos(in.how.z), sin(in.how.z)) * (2.1f - 2.0f * in.how.x)))), song = half(in.how.y); half3 sung = color(w.song);
    return half4(done(away(f, noise, mix(mix(color(w.puff2), sung * 0.72h, song), mix(color(w.puff), sung, song), half(step(-0.25f, dot(u, normalize(float2(-0.5f, 0.8f)))))), in.at)).xyz, there);
}
struct InFlake { float4 position [[position]]; float2 u; float3 at [[flat]]; };
vertex InFlake flake_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *flakes [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    InFlake o; o.u = float3(corners[id].at).xy; o.at = flakes[i].xyz; o.position = facing(f, o.at, o.u, flakes[i].w); return o;
}
fragment half4 flake(InFlake in [[stage_in]], constant Frame &f [[buffer(1)]], constant SnowTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]]) { return half4(done(away(f, noise, color(w.flake), in.at)).xyz, half(step(dot(in.u, in.u), 1.0f))); }

// The sky.

/// Ribbons folded like paper. Each pleat has a bright side and a dark one, a point of its own at the top, and all of them hang from one slow line. When somebody
/// is answered, a color runs along it from where they stand. fw: how much a pixel sees.
inline half3 sky_lights(constant Frame &f, constant SnowTold &w, texture2d<float> noise, half3 c, float3 v, float fw) {
    float az = atan2(v.x, -v.z), T = f.eye_time.w, much = w.lights.x, run_to = w.lights.y, heard = w.lights.z, here = az - w.hand.x, by = w.hand.z * exp(-here * here * 70.0f); half3 sky = color(f.hour.sky), song = color(w.song);
    for (int i = 1; i >= 0; i--) {
        float k = float(i), s = k * 3.7f + 1.0f, line = (i == 0 ? 0.154f : 0.292f) + 0.03f * sin(az * (8.0f - k * 3.0f) + T * 0.12f + s) + 0.012f * sin(az * 19.0f - T * 0.17f + s * 2.0f) - heard * 0.012f * (1.0f - k); line = mix(line, w.hand.y - 0.07f + k * 0.075f, by * (0.9f - 0.3f * k)); // they come to a finger
        float p = az * (31.0f - k * 7.0f) + 1.3f * sin(az * 9.0f + T * 0.1f + s) + T * 0.05f, id = floor(p), at = p - id, tip = 1.0f - abs(at - 0.5f) * 2.0f;
        float there = max(ramp(0.3f, 0.52f, soft(noise, float2(az * 5.0f + s * 7.0f + 20.0f, T * 0.05f + s))), min(1.0f, by * 1.6f)), tall = (0.035f + 0.15f * soft(noise, float2(id * 3.1f + s * 11.0f, T * 0.3f + id)) * (0.45f + 0.55f * tip)) * there * much * (1.0f + 0.35f * heard + 0.5f * by);
        float y = v.y - line + 0.006f * tip, a = fw * 0.8f + 1e-4f, within = ramp(-a, a, y) * ramp(-a, a, tall - y) * step(0.004f, tall), q = y / max(tall, 0.001f);
        half run = half(max(step(abs(az - w.hand.w), run_to * 1.1f - k * 0.06f) * step(0.02f, heard), step(0.42f + 0.1f * k, by))), side = half(step(0.5f, at)); half3 one = mix(color(w.lit), song, run), two = mix(color(w.lit2), mix(song, sky, 0.5h), run), three = mix(color(w.lit3), mix(song, sky, 0.78h), run);
        c = mix(c, q < 0.3f - 0.1f * float(side) ? mix(one, two, side * 0.55h) : q < 0.62f - 0.12f * float(side) ? mix(two, three, side * 0.6h) : mix(three, sky, side * 0.45h), half(within));
    }
    return c;
}
fragment half4 snow_sky(InSky in [[stage_in]], constant Frame &f [[buffer(1)]], constant SnowTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]]) {
    float3 v = normalize(in.way); float fw = fwidth(v.y); half3 c = sky_at(f, v, fw, 0.9f); c = mix(c, stars_in(f, c, v), 0.9h); half3 bare = c; if (w.lights.x > 0.01f) c = sky_lights(f, w, noise, c, v, fw);
    c = mix(c, v.y < 0.03f + 0.01f * sin(v.x * 9.0f) ? color(f.hour.far) : mix(color(f.hour.far), color(f.hour.sky), 0.22h), half(w.lights.w));
    // Quieter where the words are, unless somebody has just been answered.
    float2 o = float2(dot(v, normalize(f.across.xyz)), dot(v, normalize(f.upward.xyz))) / max(dot(v, f.ahead.xyz), 0.01f) / float2(0.196f, 0.4245f);
    return done(mix(c, bare, half(0.68f * ramp(0.48f, 0.6f, o.y) * ramp(1.0f, 0.9f, o.y) * ramp(1.0f, 0.55f, o.x) * (1.0f - max(w.lights.z, w.hand.z)))));
}
