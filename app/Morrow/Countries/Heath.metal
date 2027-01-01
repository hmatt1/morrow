// Ember heath: its ground, which is the most expensive there is, slabs, heather, a bowl of warm water, and steam. Countries/Heath.swift in the core names
// these functions. Textures 5 and 6 are the map of the cracks and the plates themselves (Crust.swift).
#include "../Kit/Kit.h"

/// `HeathTold` in Countries/Heath.swift, where each name is explained.
struct HeathTold {
    float4 stone[5], wave[2], calm;
    float4 sip, gone[4];
    float4 bell, bell2, stem, stem2, steam, steam2;
};

/// How far to the nearest crack, and the plate's own chance: baked, and worked out exactly close to a crack, where the map alone makes beads. That asks nine
/// times, so only where a texel of the map (0.12 wide) could reach over the crack. off: how far off the eye is; further off the map's smaller pictures count.
inline float2 crack_at(texture2d<float> plates, float2 p, float2 baked, float off) {
    if (baked.x > (off < 8.0f ? 0.2f : 0.25f)) return baked;
    float2 g = (p / 60.0f + 0.5f) * 26.0f, r[9], m = 0.0f; int2 b = int2(floor(g)); float l = 9.0f, id = 0.0f, d = 9.0f;
    for (int i = 0; i < 9; i++) {
        int2 c = b + int2(i % 3 - 1, i / 3 - 1), w = ((c % 26) + 26) % 26; float4 t = plates.read(uint2(w), 0);
        r[i] = t.xy + float2(c - w) - g; float q = dot(r[i], r[i]); if (q < l) { l = q; m = r[i]; id = t.z; }
    }
    for (int i = 0; i < 9; i++) { float2 v = r[i] - m; if (dot(v, v) > 1e-5f) d = min(d, dot(0.5f * (m + r[i]), normalize(v))); }
    return float2(d * (60.0f / 26.0f), id);
}
/// How much the ground glows at a place. h: what of it comes from below by itself, `from_below`, or how much that is at most.
inline float warmed(constant Frame &f, constant HeathTold &m, float2 p, float h) {
    float glow = f.hour.dim_moon_heat.z;
    for (int i = 0; i < 5; i++) { float4 s = m.stone[i]; if (s.w < 0.02f) continue; float2 v = p - s.xy; h += glow * s.w * 1.1f * exp(-dot(v, v) / (s.z * s.z * 3.4f)); }
    h += 1.15f * finger_on(f, p, 7.0f); // it comes up to a finger
    for (int i = 0; i < 2; i++) { float4 w = m.wave[i]; if (w.w < 0.02f) continue; float d = (length(p - w.xy) - w.z) / 1.1f; h += w.w * exp(-d * d * (d > 0.0f ? 3.0f : 0.6f)); }
    float own = ramp(m.calm.z + 0.5f, m.calm.z, length(p - m.calm.xy)); return mix(h, own * max(h, 0.56f), m.calm.w);
}
inline float from_below(constant Frame &f, texture2d<float> noise, float2 p) {
    float time = f.eye_time.w, n = soft(noise, p * 0.33f + float2(time * 0.03f, 7.0f)) * 0.7f + soft(noise, p * 0.9f - float2(3.0f, time * 0.05f)) * 0.3f; return f.hour.dim_moon_heat.z * ramp(0.5f, 0.74f, n) * 0.9f;
}
inline float heat(constant Frame &f, constant HeathTold &m, texture2d<float> noise, float2 p) { return warmed(f, m, p, from_below(f, noise, p)); }
/// How wide a crack is that is so warm, seen from so far off.
inline float crack_wide(float d, float h) { return (0.009f + 0.0021f * min(d, 16.0f)) * (1.0f + 1.15f * min(h, 1.3f)) + d * 0.0003f; }

fragment half4 heath_ground(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant HeathTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]],
                            depth2d<float> own [[texture(4)]], texture2d<float> cracks [[texture(5)]], texture2d<float> plates [[texture(6)]]) {
    constexpr sampler far_off(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(4));
    float3 p = in.at, n = normalize(in.normal); float2 q = p.xz, qx = dfdx(q), qy = dfdy(q); float d = length(p - f.eye_time.xyz);
    float2 k = crack_at(plates, q, cracks.sample(far_off, q / 60.0f + 0.5f).xy, d); half s = half(step(0.55f, k.y));
    half3 a = mix(color(f.hour.ground), color(f.hour.root), s), b = mix(color(f.hour.ground2), color(f.hour.root2), s), ember = color(f.hour.ember), st = color(f.hour.stone), st2 = color(f.hour.stone2);
    // How warm it is counts only in a crack and along it. So that is asked only there, and a little further, or `edge` would see a step where there is none.
    float dc = k.x, h = 0.0f, near = k.x; for (int i = 0; i < 5; i++) near = min(near, length(q - m.stone[i].xy) - m.stone[i].z - 0.05f);
    float most = warmed(f, m, q, f.hour.dim_moon_heat.z * 0.9f), widest = crack_wide(d, most) * (1.0f + 0.75f * most);
    if (near < widest + 0.8f * (widest - crack_wide(d, 0.0f)) + 0.03f + d * 0.003f) { dc += 0.012f * (soft(noise, q * 5.0f) - 0.5f); h = heat(f, m, noise, q); }
    for (int i = 0; i < 5; i++) { // flat stones to sleep on. What fwidth would say is worked out by hand, since it isn't defined inside a branch
        float4 S = m.stone[i]; float2 v = q - S.xy; float r = length(v); if (r > S.z + 0.295f) continue;
        float l = r + 0.09f * (soft(noise, q * 2.2f + float(i) * 5.0f) - 0.5f); if (l >= S.z + 0.25f) continue;
        v /= max(r, 1e-4f);
        float w = (abs(dot(v, qx)) + abs(dot(v, qy))) * 0.75f + 1e-4f, on = ramp(-w, w, S.z - l), hot = on * S.w * ramp(-w, w, l - S.z * 0.74f);
        dc = mix(min(dc, l - S.z), 9.0f, on); h = max(h, S.w * 1.3f);
        a = mix(mix(a, st, half(on)), mix(st, ember, 0.55h), half(hot)); b = mix(mix(b, st2, half(on)), mix(st2, ember, 0.55h), half(hot));
    }
    float wide = crack_wide(d, h); half rim = half(edge(wide * (1.0f + 0.75f * h) - dc) * step(0.12f, h));
    a = mix(a, mix(a, ember, 0.42h), rim); b = mix(b, mix(b, ember, 0.36h), rim);
    half in_crack = half(edge(wide - dc)); half3 fire = mix(color(f.hour.crack), ember, half(ramp(0.1f, 0.34f, h)));
    fire = mix(fire, color(f.hour.gold), half(edge(wide * 0.5f - dc) * ramp(0.5f, 0.62f, h))); a = mix(a, fire, in_crack); b = mix(b, fire, in_crack);
    return two_tones(f, noise, shade, own, p, n, a, b, 0.16f);
}

// Slabs. Each is drawn whole, or, while it goes away because somebody is behind it, in patches one sees through. That is mixed and not discarded, and it
// costs nothing as long as none of them goes.

struct OnSlab { float4 position [[position]]; float3 at, normal; float gone [[flat]]; };
inline OnSlab slab_at(constant Frame &f, constant HeathTold &m, Corner c, bool going) {
    int i = int(float3(c.lit).x + 0.5f); OnSlab o; o.at = float3(c.at); o.normal = float3(c.normal); o.gone = m.gone[i / 4][i % 4];
    o.position = (o.gone > 0.0f) == going && o.gone < 0.88f ? f.to_picture * float4(o.at, 1.0f) : float4(2.0f, 2.0f, 0.5f, 1.0f); return o; // all corners at one point: no triangle
}
vertex OnSlab heath_slab_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], constant HeathTold &m [[buffer(4)]], uint id [[vertex_id]]) { return slab_at(f, m, corners[id], false); }
vertex OnSlab heath_going_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], constant HeathTold &m [[buffer(4)]], uint id [[vertex_id]]) { return slab_at(f, m, corners[id], true); }
fragment half4 heath_slab(OnSlab in [[stage_in]], constant Frame &f [[buffer(1)]], constant HeathTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 p = in.at; half3 a = color(f.hour.ridge), b = color(f.hour.ridge2); float y = p.y - land.sample(once, p.xz / f.drift_world_fear.z + 0.5f).x;
    if (y < 0.4f) { float h = heat(f, m, noise, p.xz); b = mix(b, mix(b, color(f.hour.ember), 0.5h), half(step(y, 0.05f + 0.16f * h) * step(0.3f, h))); }
    half4 c = two_tones(f, noise, shade, own, p, normalize(in.normal), a, b, 0.12f);
    c.w = in.gone > 0.0f ? half(step(in.gone, 0.12f + 0.76f * soft(noise, float2(p.x + p.z, p.y) * 1.9f))) : 1.0h; return c;
}
fragment half4 heath_mountain(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    return two_tones(f, noise, shade, own, in.at, normalize(in.normal), color(f.hour.ridge), color(f.hour.ridge2), 0.12f);
}

// The bowl, and the water in it.

fragment half4 heath_stone(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    return two_tones(f, noise, shade, own, in.at, normalize(in.normal), color(f.hour.stone), color(f.hour.stone2), 0.12f);
}
fragment half4 heath_bowl(OnThing in [[stage_in]], constant Frame &f [[buffer(1)]], constant HeathTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 p = in.at, n = normalize(in.normal); float w = soft(noise, p.xz * float2(5.0f, 15.0f) + float2(f.eye_time.w * 0.25f, 0.0f)), ring = step(abs(length(p.xz - m.sip.xy) - m.sip.z * 0.32f), 0.012f) * step(m.sip.z, 1.1f);
    half3 a = mix(color(f.hour.low), color(m.steam), half(max(step(0.6f, w), ring))), b = mix(a, color(f.hour.veil), 0.25h);
    half3 c = lamps(f, noise, mix(b, a, half(tone(f, noise, shade, own, p, n, 0.12f))), p, n), glow = color(f.hour.ember) * half(0.16f * f.hour.dim_moon_heat.z * step(0.3f, length(p.xz - float2(1.3f, -1.75f))));
    return done(away(f, c + glow, p));
}

// Steam: balls of paper that come out of a vent, grow, lean with the wind and are gone. Each is a square that knows it is round. Two rows: where it comes out,
// and how much does; when, how large, how hard it blows there now, and which way the ball leans.

struct InSteam { float4 position [[position]]; float2 u; float3 middle [[flat]]; float3 x [[flat]]; float3 y [[flat]]; float3 z [[flat]]; float radius [[flat]]; };
vertex InSteam heath_steam_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *balls [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 C = balls[i * 2], H = balls[i * 2 + 1], who = f.seen; float S = C.w, k = fract(H.x + f.eye_time.w * 0.11f / sqrt(S)), q = H.z; float3 eye = f.eye_time.xyz; InSteam o;
    o.radius = S * H.y * (0.17f + 0.43f * pow(k, 0.8f)) * ramp(1.0f, 0.45f, k) * ramp(-0.02f, 0.05f, k) * (0.35f + 0.65f * q);
    float2 g = eye.xz - who.xy, w = C.xz - who.xy; float far = length(g); g /= far; // none between us and whoever is looked at
    o.radius *= 1.0f - ramp(-0.4f, 0.6f, dot(w, g)) * ramp(S * 1.5f + who.z * 1.6f, S * 0.9f + who.z, abs(dot(w, float2(-g.y, g.x)))) * step(dot(w, g), far + 3.0f);
    float3 c = C.xyz; c.y += S * 2.5f * pow(k, 0.8f) * (0.55f + 0.45f * q); float2 aside = f.wind.xy * (f.wind.z * 3.4f + 0.1f) * S * k * k * 1.7f + S * (0.08f + 0.34f * k) * float2(sin(H.w * 40.0f + k * 2.0f), cos(H.w * 70.0f + k * 2.0f)); c.x += aside.x; c.z += aside.y;
    o.z = normalize(eye - c); o.x = normalize(cross(float3(0.0f, 1.0f, 0.0f), o.z)); o.y = cross(o.z, o.x); o.middle = c; o.u = float3(corners[id].at).xy * 1.04f;
    o.position = f.to_picture * float4(c + (o.x * o.u.x + o.y * o.u.y) * o.radius, 1.0f); return o;
}
/// A ball stands nearer than the square it is drawn on, so the GPU may still leave out what is hidden.
struct SteamPixel { half4 color [[color(0)]]; float depth [[depth(less)]]; };
fragment SteamPixel heath_steam(InSteam in [[stage_in]], constant Frame &f [[buffer(1)]], constant HeathTold &m [[buffer(4)]]) {
    float2 u = in.u; float r = length(u), a = fwidth(r), cover = ramp(1.0f, 1.0f - a * 1.5f, r) * step(0.004f, in.radius); float3 n = in.x * u.x + in.y * u.y + in.z * sqrt(max(0.0f, 1.0f - r * r)), p = in.middle + n * in.radius;
    float l = dot(normalize(n + float3(0.0f, 0.5f, 0.0f)), f.sun.xyz) + 0.1f, w = fwidth(l); half3 c = mix(color(m.steam2), color(m.steam), half(ramp(-w, w, l)));
    float4 at = f.to_picture * float4(p, 1.0f); SteamPixel o; o.color = half4(done(away(f, c, p)).xyz, half(cover)); o.depth = at.z / at.w; return o;
}

vertex OnSprout heath_heather_corner(const device float4 *shape [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *plants [[buffer(2)]], constant uint &first [[buffer(3)]],
                                     texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]], texture2d<float> tracks [[texture(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 plant = plants[first + i]; return sprout(f, noise, ground_at(f, land, tracks, plant), plant, shape[id], 0.36f * plant.w, 0.7f, true);
}
fragment half4 heath_heather(OnSprout in [[stage_in]], constant Frame &f [[buffer(1)]], constant HeathTold &m [[buffer(4)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    half tip = half(step(0.8f, in.high)); half3 a = mix(color(m.bell), color(f.hour.flash), tip * 0.55h), b = mix(color(m.bell2), color(m.bell), tip * 0.6h);
    if (in.kind < 0.5f || in.high < 0.2f) { a = color(m.stem); b = color(m.stem2); }
    if (in.high < 0.5f) { half g = half(step(0.55f, heat(f, m, noise, in.at.xz))) * 0.6h; half3 ember = color(f.hour.ember); a = mix(a, ember, g); b = mix(b, ember, g); }
    return sprout_color(f, noise, shade, own, in, a, b);
}
