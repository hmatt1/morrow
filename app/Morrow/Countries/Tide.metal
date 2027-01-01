// Tidelands: sand and sea as one surface, rock in planes, kelp that stands as high as the water does, crabs, stars, fish, and a moon that is there by day as
// well. Countries/Tide.swift in the core names these functions.
#include "../Kit/Kit.h"

/// `TideTold` in Countries/Tide.swift, where each name is explained.
struct TideTold {
    float4x4 to_mirror;
    float4 sea;
    float4 lap;
    float4 pool[4];
    float4 dry, off;
    float4 moon;
    float4 ring[10];
    float4 film, foam, rock, rock2, shell, shell2, weed, weed2, cap, luna, luna2, kelp, kelp2, star, star2, fish;
};

/// How high the water stands at a place: the sea, or a pool that it has left.
inline float surface_at(constant TideTold &w, float2 p) {
    float l = w.sea.x; for (int i = 0; i < 4; i++) { float2 q = p - w.pool[i].xy; if (dot(q, q) < w.pool[i].z * w.pool[i].z) l = max(l, w.pool[i].w); } return l;
}
/// A large plain moon with its seas, in a direction. a: how soft its edge is.
inline half3 moon_in(constant TideTold &w, half3 c, float3 v, float a) {
    float3 m = w.moon.xyz; float s = length(v - m) / w.moon.w; float2 q = float2(dot(v - m, normalize(float3(-m.z, 0.0f, m.x))), v.y - m.y) / w.moon.w; half3 pale = color(w.luna2); a += 1e-4f;
    c = mix(c, pale, half((1.0f - ramp(1.5f - a, 1.5f + a, s)) * 0.28f));
    float sea = step(length(q - float2(-0.3f, 0.25f)), 0.36f) + step(length(q - float2(0.12f, -0.05f)), 0.27f) + step(length(q - float2(0.36f, -0.42f)), 0.2f) + step(length(q - float2(0.42f, 0.38f)), 0.15f);
    return mix(c, mix(color(w.luna), pale, half(min(1.0f, sea) * 0.6f)), half(1.0f - ramp(1.0f - a, 1.0f + a, s)));
}
fragment half4 tide_sky(InSky in [[stage_in]], constant Frame &f [[buffer(1)]], constant TideTold &w [[buffer(4)]]) {
    float3 v = normalize(in.way); return done(moon_in(w, stars_in(f, sky_at(f, v, fwidth(v.y), 1.1f), v), v, fwidth(length(v - w.moon.xyz)) / w.moon.w));
}

// Sand and sea.

struct OnShore { float4 position [[position]]; float3 at, normal; };
/// It stands as high as the higher of the two. Under the flat rocks it gives way: they are of stone.
vertex OnShore shore_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], constant TideTold &w [[buffer(4)]], uint id [[vertex_id]]) {
    OnShore o; o.at = float3(corners[id].at); o.normal = float3(corners[id].normal);
    if (length((o.at.xz - w.dry.xy) * float2(1.0f, 1.15f)) < w.dry.z * 0.97f || length((o.at.xz - w.off.xy) * float2(1.0f, 1.15f)) < w.off.z * 0.97f) o.at.y -= 0.25f;
    float s = surface_at(w, o.at.xz); if (s > o.at.y) { o.at.y = s; o.normal = float3(0.0f, 1.0f, 0.0f); }
    o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
/// What one sees of the sky and of whatever stands there, in wet ground. push: how the picture is broken. a: how soft the edges of the sky are.
inline half3 mirrored(constant Frame &f, constant TideTold &w, texture2d<float> mirror, float3 p, float2 push, float a) {
    float3 v = normalize(p - f.eye_time.xyz); v.y = abs(v.y) + 0.012f + push.y; v.x += push.x; v = normalize(v);
    float4 m = w.to_mirror * float4(p + float3(push.x * 2.2f, 0.0f, 0.0f), 1.0f), g = mirror.sample(once, float2(m.x, -m.y) / m.w * 0.5f + 0.5f, level(0.0f));
    return mix(moon_in(w, bands_at(f, v, a), v, 0.035f), undone(half3(g.xyz / max(g.w, 0.001f))), half(step(0.5f, g.w)));
}
/// Rings where something touched it: narrower and quicker than on a pond.
inline float shore_rings(constant TideTold &w, float2 p, float far) {
    float k = 0.0f;
    for (int i = 0; i < 10; i++) {
        float4 R = w.ring[i]; if (R.z > 2.4f) continue; float l = length(p - R.xy), q = sqrt(R.w), wide = (0.016f + 0.014f * R.w) * (1.0f + far * 0.05f);
        k = max(k, max(step(abs(l - R.z * 0.6f * q), wide * (1.0f - R.z / 2.4f)), step(abs(l - R.z * 0.34f * q), wide * 0.7f * max(0.0f, 1.0f - R.z / 1.5f))));
    }
    return k;
}
/// What the sand's color is made of at a place: two slow noises, how high the land is, how high the water, how flat that is, and how far off.
struct Shore { float2 p; float n0, n1, high, level, steep, far; bool pool; };

/// The sea itself, or a pool: shallow and deep, the mirror, waves that break far out, and lace along its edge.
inline half3 water_color(constant Frame &f, constant TideTold &w, texture2d<float> noise, texture2d<float> mirror, Shore s, float3 at, float graze, float2 push, float soften) {
    float time = f.eye_time.w, deep = s.level - s.high, off = deep / s.steep; half3 dark = color(f.hour.water), light = color(f.hour.water2), foam = color(w.foam);
    half3 c = mix(light, dark, half(step(0.1f + 0.03f * s.n0, deep))); c = mix(c, dark * 0.82h, half(step(0.24f + 0.05f * s.n0, deep)));
    float2 q = s.p - float2(0.0f, time * 0.22f); float band = step(0.69f, soft(noise, q * float2(0.45f, 2.6f)) * 0.6f + soft(noise, q * float2(1.3f, 6.5f) + 5.0f) * 0.4f); push.x += 0.010f * sin(s.p.y * 9.0f + time * 1.5f);
    half3 seen = mirrored(f, w, mirror, at, push, soften); if (!s.pool) c = mix(c, light, half(band * 0.8f)); c = mix(c, seen, half(mix(0.16f, 0.74f, graze) * (1.0f - band * 0.45f)));
    float lace;
    if (s.pool) lace = step(off, 0.05f) * 0.5f; else {
        float roll = s.p.y * 0.17f - time * 0.11f + 0.35f * soft(noise, s.p * float2(0.12f, 0.05f));
        c = mix(c, foam, half(step(fract(roll), 0.07f * ramp(-17.0f, -26.0f, s.p.y)) * step(0.42f, soft(noise, float2(s.p.x * 0.16f + floor(roll) * 7.0f, floor(roll) * 3.0f)))));
        lace = step(off, 0.10f + 0.30f * s.n0) + step(abs(off - 0.95f - 0.9f * s.n0), 0.05f + 0.05f * s.n1) * step(0.45f, s.n1);
    }
    return mix(c, foam, half(min(1.0f, max(lace, shore_rings(w, s.p, s.far)))));
}
fragment half4 shore(OnShore in [[stage_in]], constant Frame &f [[buffer(1)]], constant TideTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]], texture2d<float> tracks [[texture(2)]],
                     depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]], texture2d<float> mirror [[texture(7)]]) {
    float2 P = in.at.xz, uv = P / f.drift_world_fear.z + 0.5f; float4 L = land.sample(once, uv); float press = tracks.sample(once, uv).x, time = f.eye_time.w; float3 n = normalize(in.normal), from = normalize(f.eye_time.xyz - in.at);
    Shore s; s.p = P; s.n0 = soft(noise, P * float2(0.8f, 2.1f)); s.n1 = soft(noise, P * float2(2.6f, 6.0f) + 9.0f); s.high = L.x; s.steep = max(length(L.yz), 0.010f); s.far = length(in.at - f.eye_time.xyz); s.level = surface_at(w, P); s.pool = s.level > w.sea.x + 0.0001f;
    if (!s.pool) s.level += 0.010f * sin(time * 0.75f + P.y * 0.4f + s.n0 * 5.0f) + 0.004f * sin(time * 1.9f + P.x * 0.7f);
    // One wave that comes up to a finger: a sheet of water over the sand, thinner toward its edge, and where it has been the sand stays wet for a while.
    float curve = 0.26f * (s.n0 - 0.5f) - 0.07f * min((P.x - w.lap.x) * (P.x - w.lap.x), 40.0f) - P.y; bool low_ = L.x < 0.15f, lapped = low_ && w.lap.z + curve > 0.0f;
    if (w.lap.w > 0.0f && low_ && w.lap.y + curve > 0.0f) s.level = max(s.level, L.x + (0.004f + 0.05f * ramp(0.0f, 1.7f, w.lap.y + curve)) * w.lap.w);
    // Sand: pale where it is dry, and striped by the water that has run over it.
    half3 root = color(f.hour.root), root2 = color(f.hour.root2); float stripes = step(0.66f, soft(noise, P * float2(0.9f, 5.5f)) * 0.65f + soft(noise, P * float2(2.4f, 12.0f) + 3.0f) * 0.35f) * step(s.far, 13.0f), damp = step(s.high, w.sea.y + 0.035f + 0.03f * s.n0);
    half3 a = mix(color(f.hour.ground), color(f.hour.flash), half(step(0.1f + 0.05f * s.n0, s.high) * step(s.high, 0.9f))), b = mix(color(f.hour.ground2), root2, half(damp)); a = mix(a, root, half(max(damp, stripes * 0.55f))); a = mix(a, mix(root, root2, 0.55h), half(step(0.34f, press)));
    float rim = 9.0f; for (int i = 0; i < 4; i++) rim = min(rim, abs(length((P - w.pool[i].xy) * float2(1.0f, 1.1f)) / w.pool[i].z - 1.1f));
    bool stony = rim <= 0.17f + 0.12f * (s.n0 - 0.5f) && s.high <= 0.16f, wet = s.level > s.high, film = !stony && (lapped || s.high + 0.012f * (s.n1 - 0.5f) <= w.sea.y) && press <= 0.3f;
    if (stony) { half low = half(step(s.high, s.level + 0.05f)); a = mix(color(w.rock), color(w.weed), low); b = mix(color(w.rock2), color(w.weed2), low); }
    float soften = fwidth(from.y) + 0.002f, graze = ramp(0.34f, 0.05f, from.y); float2 push = float2((step(0.58f, s.n1) - 0.5f) * 0.012f + L.y * 0.05f, 0.0f);
    if (wet) { a = water_color(f, w, noise, mirror, s, in.at, graze, push, soften); b = mix(a, color(f.hour.water) * 0.8h, 0.42h); }
    else if (film) { a = mix(mix(color(w.film), mirrored(f, w, mirror, in.at, push, soften), half(mix(0.5f, 0.94f, graze))), color(w.foam), half(shore_rings(w, P, s.far) * 0.7f)); b = mix(a, root2, 0.5h); }
    else if (w.sea.z > 0.0f && !s.pool && (s.level - s.high) / s.steep > -0.35f * s.n0) a = mix(a, color(w.foam), half(0.7f * w.sea.z));
    if (wet || film) n = float3(0.0f, 1.0f, 0.0f);
    return two_tones(f, noise, shade, own, in.at, n, a, b, 0.12f);
}

// What stands there.

/// Rock: shells in a band where the sea leaves them, weed below that, and on top what the birds leave.
fragment half4 tide_rock(OnThing in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], constant TideTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 p = in.at, n = normalize(in.normal); if (!front) n = -n; bool near = p.z > -12.0f; float y = p.y + 0.18f * (soft(noise, p.xz * 1.1f + p.y * 0.4f) - 0.5f);
    half shells = half(near ? step(0.15f, y) * step(y, 0.25f) : step(0.2f, y) * step(y, 0.5f + 0.2f * soft(noise, p.xz * 3.0f))), low = half(step(y, near ? 0.06f : 0.2f)), top = half(step(0.8f, n.y) * max(step(2.6f, y), step(0.37f, y) * step(p.z, -2.0f) * step(-12.0f, p.z) * step(p.y, 0.7f)));
    return two_tones(f, noise, shade, own, p, n, mix(mix(mix(color(w.rock), color(w.shell), shells), color(w.weed), low), color(w.cap), top), mix(mix(color(w.rock2), color(w.shell2), shells), color(w.weed2), low), 0.14f);
}
fragment half4 tide_ridge(OnThing in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 n = normalize(in.normal); if (!front) n = -n; return two_tones(f, noise, shade, own, in.at, n, color(f.hour.ground), color(f.hour.ground2), 0.1f);
}
fragment half4 seastar(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant TideTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 n = normalize(in.normal); if (n.y < 0.0f) n = -n; return two_tones(f, noise, shade, own, in.at, n, color(w.star), color(w.star2), 0.5f * f.sun.y);
}

// Kelp: ribbons that stand as high as the water does, trail along under its skin, and lie on the sand when it has gone. Two rows each: where it holds on, and
// how long it is; which way it lies, how wide, and two chances of its own.

struct OnKelp { float4 position [[position]]; float3 at; float side; float face [[flat]]; };
/// Where a ribbon is, so far along it. t: the same, 0 to 1.
inline float3 along_kelp(constant Frame &f, constant TideTold &w, texture2d<float> land, float4 a, float4 b, float s, float t) {
    float time = f.eye_time.w, deep = max(0.0f, surface_at(w, a.xz) - a.y), up = min(s, deep * 0.97f), lies = s - up, in_ = ramp(0.03f, 0.22f, deep), way = b.x + (1.0f - in_) * 0.7f * sin(s * 2.6f + b.z * 6.0f) + in_ * (0.5f * sin(time * 0.5f + b.z * 6.0f + s * 1.8f) + 0.25f);
    float3 q = a.xyz + float3(cos(way) * lies, up, sin(way) * lies); q.xz += in_ * up * 0.25f * float2(sin(time * 0.7f + s * 2.0f + b.w * 6.0f), cos(time * 0.6f + s * 2.0f));
    float g = land.sample(once, q.xz / f.drift_world_fear.z + 0.5f, level(0.0f)).x, top = surface_at(w, q.xz); q.y = top > g ? clamp(q.y, g, top + 0.006f + 0.004f * b.z) : g + 0.012f + 0.03f * b.z * (1.0f - t * 0.6f) + 0.018f * (1.0f + sin(s * 9.0f + b.w * 6.0f)); return q;
}
vertex OnKelp kelp_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *kelp [[buffer(2)]], constant TideTold &w [[buffer(4)]], texture2d<float> land [[texture(1)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 a = kelp[i * 2], b = kelp[i * 2 + 1]; float3 c = float3(corners[id].at); float s = c.y * a.w; float3 p = along_kelp(f, w, land, a, b, s, c.y), q = along_kelp(f, w, land, a, b, s + 0.04f, c.y);
    float3 t = normalize(q - p + float3(1e-4f, 0.0f, 0.0f)), o = normalize(cross(float3(0.0f, 1.0f, 0.0f) + 0.3f * float3(sin(b.z * 9.0f), 0.0f, cos(b.z * 9.0f)), t));
    float wide = b.y * (0.35f + 0.65f * sin(3.1416f * min(1.0f, 0.14f + c.y * 0.86f))) * (1.0f + 0.22f * sin(s * 17.0f + c.x * 1.6f + b.z * 9.0f));
    OnKelp k; k.at = p + o * c.x * wide; k.side = c.x; k.face = b.z > 0.5f ? 1.0f : -1.0f; k.position = f.to_picture * float4(k.at, 1.0f); return k;
}
fragment half4 kelp(OnKelp in [[stage_in]], constant Frame &f [[buffer(1)]], constant TideTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    half t = half(step(0.5f, shaded(f, shade, own, in.at, float3(0.0f, 1.0f, 0.0f)))), fold = half(step(0.0f, in.side * in.face)); half3 a = color(w.kelp), b = color(w.kelp2);
    return done(away(f, noise, mix(mix(b, b * 0.7h, 1.0h - fold), mix(a, b, 0.55h * (1.0h - fold)), t), in.at));
}

// Crabs. Three rows each: where, and how large; its turn; how far it has gone, how quick it is, and how high its claws are. mark says which part a corner is of.

inline float3 on_crab(const device float4 *crabs, uint i, Corner c, float2 m) {
    float3 p = float3(c.at); float4 how = crabs[i * 3 + 2]; float leg = abs(m.x);
    if (m.y > 0.5f && m.y < 1.5f) {
        if (leg < 3.5f) { float a = how.x * 30.0f + leg * 2.1f + step(0.0f, m.x) * 1.6f, far = ramp(0.8f, 1.7f, abs(p.x)); p.y += max(0.0f, sin(a)) * 0.3f * far * how.y; p.x += cos(a) * 0.22f * far * how.y; }
        else { p.y += how.z * 1.1f * ramp(0.4f, 1.1f, p.y) + how.z * 0.25f; p.x += how.z * 0.2f * sign(m.x); }
    }
    return p;
}
inline float3 set_down(float4 at, float4 q, float3 v) { float3 t = 2.0f * cross(q.xyz, v); return (v + q.w * t + cross(q.xyz, t)) * at.w + at.xyz; }
vertex OnThing crab_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *crabs [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    Corner c = corners[id]; OnThing o; o.mark = float3(c.lit); o.at = set_down(crabs[i * 3], crabs[i * 3 + 1], on_crab(crabs, i, c, o.mark.xy)); o.normal = set_down(float4(0.0f, 0.0f, 0.0f, 1.0f), crabs[i * 3 + 1], float3(c.normal)); o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
vertex float4 crab_shadow(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *crabs [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    return f.to_own * float4(set_down(crabs[i * 3], crabs[i * 3 + 1], on_crab(crabs, i, corners[id], float3(corners[id].lit).xy)), 1.0f);
}
fragment half4 crab(OnThing in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], constant TideTold &w [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 n = normalize(in.normal); if (!front) n = -n; half eye = half(step(1.5f, in.mark.y)); half3 ink = half3(0.03h, 0.02h, 0.06h); return two_tones(f, noise, shade, own, in.at, n, mix(color(w.star), ink, eye), mix(color(w.star2), ink, eye), 0.08f);
}

// Fish, when the sea is in: shadows under its skin. Two rows each: where, and how large; their turn. None where it is too shallow.

struct InSea { float4 position [[position]]; float3 at; };
vertex InSea fish_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *fish [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float3 p = float3(corners[id].at); p.x += sin(f.eye_time.w * 7.0f + p.z * 2.4f + float(i)) * 0.16f * (1.0f - p.z) * 0.6f; InSea o; o.at = set_down(fish[i * 2], fish[i * 2 + 1], p); o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
fragment half4 fish(InSea in [[stage_in]], constant Frame &f [[buffer(1)]], constant TideTold &w [[buffer(4)]], texture2d<float> land [[texture(1)]]) {
    float deep = in.at.y - land.sample(once, in.at.xz / f.drift_world_fear.z + 0.5f).x; return half4(done(away(f, color(w.fish), in.at)).xyz, half(step(0.05f, deep) * 0.8f));
}
