// Bone desert: sand that knows where the ribs' shadows fall, far dunes, bones, flowers for one day, what falls from the sky, and more stars than sky.
// Countries/Bones.swift in the core names these functions. The pool is `pool_water` in Kit.metal.
#include "../Kit/Kit.h"

/// `BonesTold` in Countries/Bones.swift, where each name is explained, and after it two rows for each rib. The water comes first, for `pool_water`.
struct BonesTold {
    Pond pond;
    float4 wet_bloom_dark_fall, middle_lift, rings;
    float4 bone, bone2, haze, gap, petal, petal2, petalb, petalb2, stem, stem2, wet, wet2, star;
    float4 rib[38];
};

/// How much of the sand at p lies in the shadow of a rib. That is worked out, not drawn into a map: such a shadow is as long as the sun says, and never ends at
/// the edge of anything. Only the ribs between here and where the sun's ray has left them all below it count: they stand in order.
inline float ribbed(constant Frame &f, constant BonesTold &m, float3 p) {
    float3 s = f.sun.xyz; float far = (7.4f - p.y) / max(s.y, 0.05f), top = far * s.x; if (min(p.x, p.x + top) > 5.6f || max(p.x, p.x + top) < -5.6f) return 0.0f;
    float k = 0.0f, aa = 0.0011f * length(p - f.eye_time.xyz) + 0.002f, z1 = p.z + s.z * far, z0 = min(p.z, z1) - 1.6f; z1 = max(p.z, z1) + 1.6f;
    for (int i = 0; i < 19; i++) {
        float4 A = m.rib[i * 2]; if (A.z > z1) continue; if (A.z < z0) break;
        float4 B = m.rib[i * 2 + 1]; float t = (A.z + B.w * p.y - p.z) / (s.z - B.w * s.y); if (t <= 0.0f) continue;
        float2 q = p.xy + s.xy * t; if (q.y > A.y + A.w + 0.5f) continue;
        float2 v = float2((q.x - A.x) * sign(B.x), q.y - A.y); float l = abs(length(v) - A.w); if (l > abs(B.x) + aa || B.z * v.y > B.y * v.x) continue;
        float h = clamp((v.y / A.w + 0.87f) / 1.87f, 0.0f, 1.0f), w = abs(B.x) * mix(1.0f, 0.2f, h * h); k = max(k, ramp(w + aa, w - aa, l));
    }
    return k;
}
fragment half4 bones_ground(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant BonesTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], texture2d<float> tracks [[texture(2)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 p = in.at, n = normalize(in.normal); half3 a = color(f.hour.ground), b = color(f.hour.ground2), b2 = color(f.hour.root2); float at = mix(0.3f, 0.1f, f.hour.dim_moon_heat.x), wetness = m.wet_bloom_dark_fall.x;
    // Each of these asks the noise only where the answer counts: ripples near by, wet sand at the pool, and after rain.
    half rip = 0.0h, wet = 0.0h; if (length(p - f.eye_time.xyz) <= 24.0f) rip = half(step(0.7f, soft(noise, float2(p.x * 0.5f + 2.2f * sin(p.z * 0.32f), p.z * 2.6f))));
    a = mix(a, color(f.hour.root), rip * 0.8h); b = mix(b, b2, rip * 0.6h); half pressed = half(step(0.52f, tracks.sample(once, p.xz / f.drift_world_fear.z + 0.5f).x)); a = mix(a, color(m.wet), pressed * 0.5h); b = mix(b, b2, pressed);
    if (p.y <= -0.02f && length(p.xz - float2(-2.3f, 1.5f)) <= 1.5f) wet = half(step(p.y, -0.05f + 0.03f * soft(noise, p.xz * 4.0f)));
    if (wetness > 0.0f) wet = max(wet, half(step(1.0f - wetness, soft(noise, p.xz * 0.9f) * 0.7f + 0.3f * soft(noise, p.xz * 3.1f))));
    a = mix(a, color(m.wet), wet); b = mix(b, color(m.wet2), wet);
    if (dot(n, f.sun.xyz) > at - 0.1f) a = mix(a, b, half(ribbed(f, m, p))); // what looks away from the sun is dark without any rib
    return two_tones(f, noise, shade, own, p, n, a, b, at);
}
/// Far dunes, cut from paper: what looks up is in the light.
fragment half4 bones_far(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]]) { return done(away(f, in.normal.y > 0.0f ? color(f.hour.ground) : color(f.hour.ground2), in.at)); }

/// A rib that has been touched trembles, the more the higher up, and is light for a moment. mark.y says how much.
vertex OnThing bones_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], constant BonesTold &m [[buffer(4)]], uint id [[vertex_id]]) {
    Corner c = corners[id]; OnThing o; o.at = float3(c.at); o.normal = float3(c.normal); o.mark = float3(c.lit); o.mark.y = 0.0f;
    for (int i = 0; i < 2; i++) {
        float which = i == 0 ? m.rings.x : m.rings.z, ago = i == 0 ? m.rings.y : m.rings.w; if (which < -0.5f || ago > 2.0f) continue;
        float4 A = m.rib[int(which + 0.5f) * 2], B = m.rib[int(which + 0.5f) * 2 + 1]; float3 p = o.at; float2 v = float2((p.x - A.x) * sign(B.x), p.y - A.y);
        if (abs(length(v) - A.w) > abs(B.x) * 1.5f + 0.05f || v.x < -0.3f * A.w || abs(p.z - A.z - B.w * p.y) > abs(B.x) * 1.6f + 0.05f) continue;
        float much = exp(-ago * 2.6f), high = ramp(-1.0f, 4.5f, p.y); o.at.z += 0.16f * much * high * sin(ago * 48.0f); o.at.x += 0.05f * much * high * sin(ago * 61.0f); o.mark.y = max(o.mark.y, much);
    }
    o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
/// Marked: a 1 where a bone is hollow. Each rib is a little further into the air than the one before it, or the whole row would run into one shape.
fragment half4 bones_bone(OnThing in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], constant BonesTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 n = normalize(in.normal); if (!front) n = -n; float row = floor((-in.at.z - 3.3f) / 3.8f); half hollow = half(step(0.5f, in.mark.x)), q = half(clamp(0.07f * row + 0.1f * (row - 2.0f * floor(row * 0.5f)), 0.0f, 0.46f) * step(0.5f, row)); half3 haze = color(m.haze), gap = color(m.gap), a = mix(mix(color(m.bone), haze, q), gap, hollow), b = mix(mix(color(m.bone2), haze, q), gap * 0.8h, hollow);
    if (in.mark.y > 0.01f) { half k = half(ramp(0.05f, 0.5f, in.mark.y)); half dark = half(m.wet_bloom_dark_fall.z); a = mix(a, mix(half3(1.0h, 0.5h, 0.12h), half3(1.0h, 0.86h, 0.5h), dark), k * 0.85h); b = mix(b, mix(half3(0.86h, 0.24h, 0.14h), half3(1.0h, 0.62h, 0.36h), dark), k * 0.8h); } // on pale bone by day only a strong color is light
    return two_tones_at_night(f, noise, shade, own, in.at, n, a, b, 0.06f);
}

// Flowers. They are all there already, and wait. How high one is says how wet it got; which kind it is depends on where it stands, and is told in place of the
// wind, which they don't show.

vertex OnSprout bones_flower_corner(const device float4 *shape [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *plants [[buffer(2)]], constant uint &first [[buffer(3)]], constant BonesTold &m [[buffer(4)]],
                                    texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]], texture2d<float> tracks [[texture(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 plant = plants[first + i]; Ground g = ground_at(f, land, tracks, plant); float own = fract(plant.z * 7.13f), bloom = m.wet_bloom_dark_fall.y, feet = max(g.track.x * 1.6f, g.track.y), near = step(0.18f, feet);
    float there = max(step(0.52f, soft(noise, g.q * 0.36f + 9.0f) * 0.6f + soft(noise, g.q * 1.1f) * 0.4f), near), now = ramp(own * 0.55f, own * 0.55f + 0.3f, bloom + feet * 0.2f * step(0.02f, bloom));
    OnSprout o = sprout(f, noise, g, plant, shape[id], 0.3f * plant.w * now * there * (0.75f + 0.6f * near) * step(-0.07f, g.land.x), 0.7f, false); o.windy = soft(noise, g.q * 0.22f + 30.0f); return o;
}
fragment half4 bones_flower(OnSprout in [[stage_in]], constant Frame &f [[buffer(1)]], constant BonesTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    bool second = in.windy >= 0.5f; float t = sprout_tone(f, shade, own, in); half3 a, b;
    if (in.kind > 1.5f) { a = second ? color(m.petal2) : color(m.petalb); b = second ? color(m.petal2) : color(m.petalb2); } else if (in.kind < 0.5f) { a = color(m.stem); b = color(m.stem2); }
    else { a = second ? color(m.petalb) : color(m.petal); b = second ? color(m.petalb2) : color(m.petal2); t = max(t, f.hour.dim_moon_heat.x); } // by night they shine
    return done(away(f, lamps(f, noise, mix(b, a, half(t)), in.at, float3(0.0f, 1.0f, 0.0f)), in.at));
}

/// What falls: by day strokes of rain, by night stars with a tail. Flat strips that go down together, each at its own pace. One row: four chances.
vertex InSky bones_rain_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *strokes [[buffer(2)]], constant BonesTold &m [[buffer(4)]], texture2d<float> land [[texture(1)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 r = strokes[i]; float3 c = float3(corners[id].at), eye = f.eye_time.xyz; float dark = m.wet_bloom_dark_fall.z, cycle = fract(r.y + f.eye_time.w * (mix(1.5f, 0.75f, dark) * (0.8f + 0.5f * r.w)));
    float2 q = (r.xz - 0.5f) * float2(17.0f, 20.0f) + float2(0.0f, -3.0f); float3 p = float3(m.middle_lift.x + q.x + (1.0f - cycle) * mix(1.4f, 4.2f, dark), 0.0f, m.middle_lift.z + q.y); p.y = land.sample(once, p.xz / f.drift_world_fear.z + 0.5f, level(0.0f)).x + (1.0f - cycle) * 8.5f;
    float on = step(r.w, m.wet_bloom_dark_fall.w * mix(1.0f, 0.16f, dark)) * step(1.3f, distance(p, eye)); float3 side = normalize(cross(float3(0.0f, 1.0f, 0.0f), p - eye));
    p += side * (c.x * mix(0.0115f, 0.02f, dark) * on) + normalize(float3(mix(0.16f, 0.5f, dark), 1.0f, 0.0f)) * (c.y * mix(0.6f, 1.5f, dark) * on); InSky o; o.way = p; o.position = f.to_picture * float4(p, 1.0f); return o;
}
fragment half4 bones_rain(InSky in [[stage_in]], constant Frame &f [[buffer(1)]], constant BonesTold &m [[buffer(4)]]) { return done(mix(mix(color(m.bone2), color(f.hour.water), 0.3h), color(m.star), half(m.wet_bloom_dark_fall.z))); }

// The sky.

fragment half4 bones_sky(InSky in [[stage_in]], constant Frame &f [[buffer(1)]]) {
    float3 v = normalize(in.way); half3 c = bands_at(f, v, fwidth(v.y)), disc = color(f.hour.disc), far = color(f.hour.far); float s = acos(clamp(dot(v, f.sun.xyz), -1.0f, 1.0f)), e = fwidth(s), R = mix(0.055f, 0.068f, f.hour.dim_moon_heat.y) * f.band_disc_pale_go.y;
    c = mix(c, mix(c, disc, 0.16h), half(ramp(R * 1.7f + e, R * 1.7f - e, s))); c = mix(c, disc, half(ramp(R + e, R - e, s)));
    float3 n = normalize(float3(0.5f, 0.62f, 0.6f)), x = normalize(cross(n, float3(0.0f, 1.0f, 0.0f))); float o = dot(v, n), a = atan2(dot(v, x), dot(v, cross(n, x))), w = 0.1f + 0.05f * sin(a * 5.0f) + 0.03f * sin(a * 13.0f + 1.0f), q = fwidth(o) + 1e-4f, dark = ramp(0.55f, 0.85f, f.hour.dim_moon_heat.x);
    c = mix(c, mix(c, far, 0.55h), half(ramp(w + q, w - q, abs(o + 0.03f * sin(a * 4.0f))) * dark)); c = mix(c, mix(c, far, 0.6h), half(ramp(w * 0.45f + q, w * 0.45f - q, abs(o + 0.02f + 0.03f * sin(a * 7.0f))) * dark)); return done(c); // a river of them, too far to be told apart
}
struct OnSky { float4 position [[position]]; float much [[flat]]; };
/// A little before the sky and behind everything else, in this direction from the eye.
inline float4 up_there(constant Frame &f, float3 way) { float4 p = f.to_picture * float4(f.eye_time.xyz + way, 1.0f); p.z = p.w * 0.99999f; return p; }
/// Stars: diamonds cut from paper, in three sizes. Two rows: the way there, and how large it is; two chances of its own.
vertex OnSky bones_star_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *stars [[buffer(2)]], constant BonesTold &m [[buffer(4)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 d = stars[i * 2], r = stars[i * 2 + 1]; float3 c = float3(corners[id].at), x = normalize(cross(float3(0.0f, 1.0f, 0.0f), d.xyz)), y = cross(d.xyz, x); float big = step(0.0016f, d.w), s = d.w * step(r.x * 0.9f + 0.05f, m.wet_bloom_dark_fall.z) * (1.0f + big * 0.22f * sin(f.eye_time.w * (1.0f + 2.0f * r.y) + r.x * 40.0f));
    OnSky o; o.much = mix(0.55f + 0.45f * r.y, 1.0f, big); o.position = up_there(f, d.xyz + (x * c.x + y * c.y) * s); return o;
}
fragment half4 bones_star(OnSky in [[stage_in]], constant Frame &f [[buffer(1)]], constant BonesTold &m [[buffer(4)]]) { return done(mix(color(f.hour.mid), color(m.star), half(in.much))); }
/// The one that was. Four rows: the corners of a star or a line, going round, with a 1 if it is a line.
vertex OnSky bones_ancient_corner(constant Frame &f [[buffer(1)]], const device float4 *quads [[buffer(2)]], constant BonesTold &m [[buffer(4)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 q = quads[i * 4 + (id == 2 ? 3 : id == 3 ? 2 : id)]; OnSky o; o.much = mix(1.0f, 0.3f + 0.4f * m.middle_lift.w, q.w); o.position = up_there(f, q.xyz); return o;
}
fragment half4 bones_ancient(OnSky in [[stage_in]], constant Frame &f [[buffer(1)]], constant BonesTold &m [[buffer(4)]]) { return done(mix(color(f.hour.mid), color(m.star), half(in.much))); }
