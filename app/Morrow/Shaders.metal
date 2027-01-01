// One pair of functions for each `Surface` in Frame.swift, and one for each shadow. Shared things are in Look.h.
//
// Buffers: 0 corners, 1 the frame, 2 plants or clouds, 3 what is different from call to call.
// Textures: 0 noise, 1 land (height and slopes), 2 tracks (pressed, worn), 3 shadow of the country, 4 shadow of who lives there, 5 and 6 the
// heath's cracks and plates.
// Nothing uses discard: an iPhone finds out by itself what is in front, and discard would spoil that. Only clouds say their own depth.
#include "Look.h"

// Ground.

struct OnLand { float4 position [[position]]; float3 at, normal; };

vertex OnLand land_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], uint id [[vertex_id]]) {
    OnLand o; o.at = float3(corners[id].at); o.normal = float3(corners[id].normal); o.position = f.to_picture * float4(o.at, 1.0f); return o;
}

fragment half4 wind_ground(OnLand in [[stage_in]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]], texture2d<float> tracks [[texture(2)]],
                           depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 p = in.at, n = normalize(in.normal); float d = length(p - f.eye_time.xyz), worn = tracks.sample(once, p.xz / f.drift_world_fear.z + 0.5f).y;
    half3 a = color(f.hour.ground), b = color(f.hour.ground2), r = color(f.hour.root), r2 = color(f.hour.root2); half dim = half(f.hour.dim_moon_heat.x);
    float s = soft(noise, p.xz * float2(1.6f, 0.55f)) * 0.6f + soft(noise, p.xz * float2(4.2f, 1.3f) + 3.0f) * 0.4f;
    half tick = half(step(0.6f, s) * step(10.0f, d) * 0.8f), near = half(step(d, 12.0f));
    a = mix(mix(a, r, tick), r, near); b = mix(mix(b, r2, tick), r2, near);
    half3 earth = mix(half3(0.62h, 0.5h, 0.16h), half3(0.13h, 0.33h, 0.3h), dim), earth2 = mix(half3(0.13h, 0.33h, 0.2h), half3(0.02h, 0.09h, 0.1h), dim);
    half e = half(min(1.0f, step(0.42f + 0.25f * soft(noise, p.xz * 5.0f), worn) + step(p.y, -1.35f + 0.16f * soft(noise, p.xz * 2.0f))));
    a = mix(a, earth, e); b = mix(b, earth2, e);
    float t = tone(f, noise, shade, own, p, n, mix(0.3f, 0.1f, f.hour.dim_moon_heat.y));
    return done(away(f, lamps(f, mix(b, a, half(t)), p, n), p));
}

/// How far to the nearest crack, and the plate's own chance: baked, and worked out exactly close to a crack, where the map alone makes beads.
inline float2 crack_at(texture2d<float> plates, float2 p, float2 baked) {
    if (baked.x > 0.25f) return baked;
    float2 g = (p / 60.0f + 0.5f) * 26.0f, r[9], m = 0.0f; int2 b = int2(floor(g)); float l = 9.0f, id = 0.0f, d = 9.0f;
    for (int i = 0; i < 9; i++) {
        int2 c = b + int2(i % 3 - 1, i / 3 - 1), w = ((c % 26) + 26) % 26; float4 t = plates.read(uint2(w), 0);
        r[i] = t.xy + float2(c - w) - g; float q = dot(r[i], r[i]); if (q < l) { l = q; m = r[i]; id = t.z; }
    }
    for (int i = 0; i < 9; i++) { float2 v = r[i] - m; if (dot(v, v) > 1e-5f) d = min(d, dot(0.5f * (m + r[i]), normalize(v))); }
    return float2(d * (60.0f / 26.0f), id);
}
/// How much the ground glows at a place.
inline float heat(constant Frame &f, texture2d<float> noise, float2 p) {
    float time = f.eye_time.w, glow = f.hour.dim_moon_heat.z, n = soft(noise, p * 0.33f + float2(time * 0.03f, 7.0f)) * 0.7f + soft(noise, p * 0.9f - float2(3.0f, time * 0.05f)) * 0.3f;
    float h = glow * ramp(0.5f, 0.74f, n) * 0.9f;
    for (int i = 0; i < 5; i++) { float4 s = f.warm[i]; if (s.w < 0.02f) continue; float2 v = p - s.xy; h += glow * s.w * 1.1f * exp(-dot(v, v) / (s.z * s.z * 3.4f)); }
    for (int i = 0; i < 2; i++) { float4 w = f.wave[i]; if (w.w < 0.02f) continue; float d = (length(p - w.xy) - w.z) / 1.1f; h += w.w * exp(-d * d * (d > 0.0f ? 3.0f : 0.6f)); }
    float own = ramp(f.calm.z + 0.5f, f.calm.z, length(p - f.calm.xy)); return mix(h, own * max(h, 0.56f), f.calm.w);
}

fragment half4 heath_ground(OnLand in [[stage_in]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]],
                            depth2d<float> own [[texture(4)]], texture2d<float> cracks [[texture(5)]], texture2d<float> plates [[texture(6)]]) {
    constexpr sampler far_off(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(4));
    float3 p = in.at, n = normalize(in.normal); float2 q = p.xz, qx = dfdx(q), qy = dfdy(q); float d = length(p - f.eye_time.xyz);
    float2 k = crack_at(plates, q, cracks.sample(far_off, q / 60.0f + 0.5f).xy); half s = half(step(0.55f, k.y));
    half3 a = mix(color(f.hour.ground), color(f.hour.root), s), b = mix(color(f.hour.ground2), color(f.hour.root2), s), ember = color(f.hour.ember), st = color(f.hour.stone), st2 = color(f.hour.stone2);
    float dc = k.x + 0.012f * (soft(noise, q * 5.0f) - 0.5f), h = heat(f, noise, q);
    for (int i = 0; i < 5; i++) { // flat stones to sleep on. What fwidth would say is worked out by hand, since it isn't defined inside a branch
        float4 S = f.warm[i]; float2 v = q - S.xy; float r = length(v); if (r > S.z + 0.295f) continue;
        float l = r + 0.09f * (soft(noise, q * 2.2f + float(i) * 5.0f) - 0.5f); if (l >= S.z + 0.25f) continue;
        v /= max(r, 1e-4f);
        float w = (abs(dot(v, qx)) + abs(dot(v, qy))) * 0.75f + 1e-4f, on = ramp(-w, w, S.z - l), hot = on * S.w * ramp(-w, w, l - S.z * 0.74f);
        dc = mix(min(dc, l - S.z), 9.0f, on); h = max(h, S.w * 1.3f);
        a = mix(mix(a, st, half(on)), mix(st, ember, 0.55h), half(hot)); b = mix(mix(b, st2, half(on)), mix(st2, ember, 0.55h), half(hot));
    }
    float wide = (0.009f + 0.0021f * min(d, 16.0f)) * (1.0f + 1.15f * min(h, 1.3f)) + d * 0.0003f; half rim = half(edge(wide * (1.0f + 0.75f * h) - dc) * step(0.12f, h));
    a = mix(a, mix(a, ember, 0.42h), rim); b = mix(b, mix(b, ember, 0.36h), rim);
    half in_crack = half(edge(wide - dc)); half3 fire = mix(color(f.hour.crack), ember, half(ramp(0.1f, 0.34f, h)));
    fire = mix(fire, color(f.hour.gold), half(edge(wide * 0.5f - dc) * ramp(0.5f, 0.62f, h))); a = mix(a, fire, in_crack); b = mix(b, fire, in_crack);
    float t = tone(f, noise, shade, own, p, n, 0.16f);
    return done(away(f, lamps(f, mix(b, a, half(t)), p, n), p));
}

fragment half4 ridge(OnLand in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]],
                     depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 n = normalize(in.normal); if (!front) n = -n;
    float t = tone(f, noise, shade, own, in.at, n, 0.1f);
    return done(away(f, lamps(f, mix(color(f.hour.ridge2), color(f.hour.ridge), half(t)), in.at, n), in.at));
}

// Things with colors of their own: tree, stones, the ball.

struct OnPaper { float4 position [[position]]; float3 at, normal; half3 lit [[flat]]; half3 dim [[flat]]; };

inline OnPaper paper_at(constant Frame &f, Corner c, float3 p) {
    OnPaper o; o.at = p; o.normal = float3(c.normal); o.lit = half3(float3(c.lit)); o.dim = half3(float3(c.dim)); o.position = f.to_picture * float4(p, 1.0f); return o;
}
/// Leaves: heaps of them, moving a little.
inline float3 crown_at(constant Frame &f, Corner c) {
    float3 p = float3(c.at), q = p * 2.3f; float t = f.wind_moved.z;
    p.x += 0.1f * sin(t * 1.6f + p.y * 1.3f + p.x) * (1.0f + f.wind.z); p.y += 0.06f * sin(t * 2.3f + p.x * 1.7f);
    return p + float3(c.normal) * 0.13f * sin(q.x * 2.1f + q.z) * sin(q.y * 2.9f + q.x) * sin(q.z * 2.3f);
}
inline float3 turned(float4 q, float3 v) { float3 t = 2.0f * cross(q.xyz, v); return v + q.w * t + cross(q.xyz, t); }
/// Things that move. slot: which of the frame's props it is.
inline float3 prop_at(constant Frame &f, uint slot, Corner c) { return turned(f.prop_turn[slot], float3(c.at)) * f.prop[slot].w + f.prop[slot].xyz; }

vertex OnPaper paper_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], uint id [[vertex_id]]) { return paper_at(f, corners[id], float3(corners[id].at)); }
vertex OnPaper crown_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], uint id [[vertex_id]]) { return paper_at(f, corners[id], crown_at(f, corners[id])); }

/// at: where the edge between the tones lies on the form.
inline half4 paper_color(constant Frame &f, texture2d<float> noise, depth2d<float> shade, depth2d<float> own, float3 p, float3 n, half3 a, half3 b, float at) {
    float t = tone(f, noise, shade, own, p, n, at); return done(away(f, noise, lamps(f, noise, night(f, mix(b, a, half(t)), t), p, n), p));
}
fragment half4 paper(OnPaper in [[stage_in]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    return paper_color(f, noise, shade, own, in.at, normalize(in.normal), in.lit, in.dim, 0.1f);
}
fragment half4 crown(OnPaper in [[stage_in]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    return paper_color(f, noise, shade, own, in.at, normalize(in.normal), in.lit, in.dim, 0.12f);
}

vertex OnPaper prop_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], constant uint &slot [[buffer(3)]], uint id [[vertex_id]]) {
    Corner c = corners[id]; OnPaper o = paper_at(f, c, prop_at(f, slot, c)); o.normal = turned(f.prop_turn[slot], float3(c.normal)); return o;
}

struct OnBall { float4 position [[position]]; float3 at, normal; float high; };
vertex OnBall ball_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], constant uint &slot [[buffer(3)]], uint id [[vertex_id]]) {
    Corner c = corners[id]; OnBall o; o.at = prop_at(f, slot, c); o.normal = turned(f.prop_turn[slot], float3(c.normal)); o.high = float3(c.at).y; o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
fragment half4 ball(OnBall in [[stage_in]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    half s = half(step(0.32f, abs(in.high)));
    return paper_color(f, noise, shade, own, in.at, normalize(in.normal), mix(half3(1.0h, 0.92h, 0.74h), half3(0.95h, 0.45h, 0.1h), s), mix(half3(0.8h, 0.45h, 0.37h), half3(0.6h, 0.16h, 0.13h), s), 0.12f);
}

// A blanket, hung out to air. In place of a color each corner says where on the cloth it is.

struct OnCloth { float4 position [[position]]; float3 at, normal; float2 u; };
vertex OnCloth cloth_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], uint id [[vertex_id]]) {
    Corner c = corners[id]; OnCloth o; o.at = float3(c.at); o.normal = float3(c.normal); o.u = float3(c.lit).xy; o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
fragment half4 cloth(OnCloth in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 n = normalize(in.normal); if (!front) n = -n;
    half s = half(step(0.5f, fract(in.u.y * 4.0f + 0.25f))); half3 a = mix(half3(1.0h, 0.92h, 0.74h), half3(0.76h, 0.045h, 0.13h), s), b = mix(half3(0.8h, 0.45h, 0.37h), half3(0.35h, 0.014h, 0.1h), s);
    if (abs(in.u.x - 0.5f) > 0.455f || abs(in.u.y - 0.5f) > 0.455f) { a = half3(0.95h, 0.62h, 0.16h); b = half3(0.62h, 0.25h, 0.13h); }
    return paper_color(f, noise, shade, own, in.at, n, a, b, -0.05f);
}

// What the air carries: dots that go with the wind, and a few birds of two folds.

struct InAir { float4 position [[position]]; float3 at; };
/// seeds: where, and how large.
vertex InAir seed_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *seeds [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    InAir o; o.at = float3(corners[id].at) * seeds[i].w + seeds[i].xyz; o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
fragment half4 seed(InAir in [[stage_in]], constant Frame &f [[buffer(1)]]) { return done(away(f, color(f.hour.cloud), in.at)); }
/// birds: three rows each. Where, and how far its wings are open; its turn; how large, which one, and how much it beats them.
vertex InAir bird_corner(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *birds [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 a = birds[i * 3], q = birds[i * 3 + 1], b = birds[i * 3 + 2]; float3 p = float3(corners[id].at);
    p.y += abs(p.x) * (0.55f * sin(f.eye_time.w * (11.0f + b.y) + b.y * 3.0f) + 0.15f) * b.z; p = p * float3(a.w, 1.0f, 1.0f) * b.x;
    InAir o; o.at = turned(q, p) + a.xyz; o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
fragment half4 bird(InAir in [[stage_in]], constant Frame &f [[buffer(1)]]) { return done(color(f.hour.root2) * 0.42h); }

// Somebody. For now a stand-in in a few still poses; what is drawn on the skin here is what Pip needs: a marked tip and socks, a nose, a mouth, eyes.

struct OnSkin { float4 position [[position]]; float3 at, normal, head; half3 lit, dim; half3 lit2 [[flat]]; half3 dim2 [[flat]]; float inside; };
inline float3 faced(constant Frame &f, float3 v) { float c = cos(f.body.w), s = sin(f.body.w); return float3(v.x * c + v.z * s, v.y, v.z * c - v.x * s); }
/// many: how many corners a pose has.
inline float3 body_at(constant Frame &f, const device Pose *poses, uint many, uint id) {
    return faced(f, mix(float3(half3(poses[uint(f.body_pose.x) * many + id].at)), float3(half3(poses[uint(f.body_pose.y) * many + id].at)), f.body_pose.z)) + f.body.xyz;
}
vertex OnSkin body_corner(const device Skin *skin [[buffer(0)]], constant Frame &f [[buffer(1)]], const device Pose *poses [[buffer(2)]], constant uint &many [[buffer(3)]], uint id [[vertex_id]]) {
    Skin k = skin[id]; OnSkin o; o.at = body_at(f, poses, many, id);
    o.normal = faced(f, mix(float3(char3(poses[uint(f.body_pose.x) * many + id].normal)), float3(char3(poses[uint(f.body_pose.y) * many + id].normal)), f.body_pose.z));
    o.lit = half3(k.lit); o.dim = half3(k.dim); o.lit2 = half3(k.lit2); o.dim2 = half3(k.dim2); o.head = float3(half3(k.head)); o.inside = float(k.inside); o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
/// An eye: q where on it, seen from the front. It has a lid, a dark pupil in its color and two lights in it, and no shadow falls on it.
inline half3 eye_color(constant Frame &f, float2 q, half3 iris, half3 around, half3 skin) {
    float open = f.body_pose.w, up = mix(-0.25f, 1.15f, open) - 0.22f * q.x * q.x, low = -1.15f + 0.28f * q.x * q.x, seen = edge(up - q.y) * edge(q.y - low), r = length(q * float2(1.0f, 0.92f));
    half3 c = mix(around, iris, half(edge(0.74f - r))); c = mix(c, iris * 0.5h, half(edge(0.53f - r))); c = mix(c, c * half3(0.62h, 0.55h, 0.7h), half(edge(q.y - up + 0.24f) * 0.8f)); c = night(f, c, 0.9f);
    half3 spark = half3(1.0h, 0.96h, 0.86h); c = mix(c, spark, half(edge(0.2f - length(q - float2(-0.27f, 0.33f))))); c = mix(c, mix(c, spark, 0.45h), half(edge(0.09f - length(q - float2(0.26f, -0.3f)))));
    float line = edge(0.075f + 0.05f * (1.0f - open) - abs(q.y - up)) * step(abs(q.x), 0.97f) + edge(length(q) - 0.955f) * seen;
    return mix(mix(skin, c, half(seen)), half3(0.035h, 0.018h, 0.045h), half(saturate(line)));
}
fragment half4 body(OnSkin in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 p = in.at, n = normalize(in.normal), h = in.head; if (!front) n = -n;
    bool eye = in.inside > 5.0f; float k = edge(in.inside), ahead = step(0.05f, h.z); half3 a = in.lit, b = in.dim, ink = half3(0.0176h, 0.013h, 0.0295h);
    a = mix(a, in.lit2, half(k)); b = mix(b, in.dim2, half(k));
    float blush = edge(0.17f - length(float2(abs(h.x) - 0.66f, h.y + 0.3f))) * ahead; a = mix(a, mix(a, half3(1.0h, 0.42h, 0.34h), 0.5h), half(blush)); b = mix(b, mix(b, half3(0.8h, 0.2h, 0.3h), 0.4h), half(blush));
    float3 m = (h - float3(0.0f, -0.526f, 1.396f)) / 0.254f; float2 e = float2(m.x / 0.46f, (m.y - 0.42f) / 0.33f); float nose = edge(1.0f - dot(e, e)) * step(0.0f, m.z);
    float q = atan2(m.x, max(m.z + 0.6f, 0.02f)) / 0.301f, mouth = edge(0.061f * (1.1f - 0.5f * abs(q)) - abs(m.y + 0.34f - 0.181f * (q * q - 0.35f))) * step(abs(q), 1.0f) * step(-0.9f, m.z);
    a = mix(mix(a, ink, half(nose)), ink * 0.5h, half(mouth)); b = mix(mix(b, ink * 0.6h, half(nose)), ink * 0.4h, half(mouth));
    float t = tone(f, noise, shade, own, p, n, 0.08f); half3 eyes = eye_color(f, h.xy, in.lit, in.dim, night(f, mix(in.dim2, in.lit2, half(t)), t));
    return done(away(f, noise, lamps(f, noise, eye ? eyes : night(f, mix(b, a, half(t)), t), p, n), p));
}

// Shadows: the same corners, no color.

vertex float4 paper_shadow(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], uint id [[vertex_id]]) { return f.to_shade * float4(float3(corners[id].at), 1.0f); }
vertex float4 crown_shadow(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], uint id [[vertex_id]]) { return f.to_shade * float4(crown_at(f, corners[id]), 1.0f); }
vertex float4 prop_shadow(const device Corner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], constant uint &slot [[buffer(3)]], uint id [[vertex_id]]) { return f.to_own * float4(prop_at(f, slot, corners[id]), 1.0f); }
vertex float4 body_shadow(constant Frame &f [[buffer(1)]], const device Pose *poses [[buffer(2)]], constant uint &many [[buffer(3)]], uint id [[vertex_id]]) { return f.to_own * float4(body_at(f, poses, many, id), 1.0f); }

// Still water, in two tones, with the wind drawn on it. The ground hides what of it lies under the land.

fragment half4 water(OnLand in [[stage_in]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]]) {
    float3 p = in.at; float deep = p.y - land.sample(once, p.xz / f.drift_world_fear.z + 0.5f).x; float2 q = p.xz - f.wind_moved.xy * 0.5f;
    float w = soft(noise, q * float2(0.9f, 3.2f)) * 0.6f + soft(noise, q * float2(2.2f, 7.0f) + 5.0f) * 0.4f;
    float light = max(step(0.64f, w), step(deep, 0.02f + 0.012f * sin(f.eye_time.w * 1.6f + p.x * 2.0f)));
    half3 c = mix(color(f.hour.water), color(f.hour.water2), half(light)); float3 v = reflect(normalize(p - f.eye_time.xyz), float3(0.0f, 1.0f, 0.0f));
    c = mix(c, color(f.hour.disc), half(step(0.975f - 0.03f * w, dot(v, f.sun.xyz)) * step(0.45f, w)));
    float far = length(p - f.eye_time.xyz), ring = 0.0f;
    for (int i = 0; i < 10; i++) { // two rings that widen and get thinner, wherever something has touched it
        float4 R = f.ring[i]; if (R.z > 2.6f || R.w < 0.01f) continue;
        float l = length(p.xz - R.xy), quick = sqrt(R.w), wide = (0.02f + 0.018f * R.w) * (1.0f + far * 0.035f);
        ring = max(ring, max(step(abs(l - R.z * 0.62f * quick), wide * max(0.0f, 1.0f - R.z / 2.6f)), step(abs(l - R.z * 0.36f * quick), wide * 0.7f * max(0.0f, 1.0f - R.z / 1.7f))));
    }
    c = mix(c, color(f.hour.water2), half(ring));
    return done(away(f, lamps(f, c, p, float3(0.0f, 1.0f, 0.0f)), p));
}

// Grass.

struct OnPlant { float4 position [[position]]; float3 at; float high; float windy [[flat]]; float3 normal [[flat]]; float own_chance [[flat]]; float clouded [[flat]]; };

/// plants: x, z, turn 0..1, size. first: where the square begins in them.
vertex OnPlant grass_corner(const device float4 *shape [[buffer(0)]], constant Frame &f [[buffer(1)]], const device float4 *plants [[buffer(2)]], constant uint &first [[buffer(3)]],
                            texture2d<float> noise [[texture(0)]], texture2d<float> land [[texture(1)]], texture2d<float> tracks [[texture(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 plant = plants[first + i], corner = shape[id]; float2 q = plant.xy, uv = q / f.drift_world_fear.z + 0.5f;
    float4 L = land.sample(once, uv, level(0.0f)), T = tracks.sample(once, uv, level(0.0f)); float3 root = float3(q.x, L.x, q.y);
    // Short on paths, where somebody has just walked, and by the water.
    float s = 0.52f * plant.w * (1.0f - 0.84f * T.y) * (1.0f - 0.66f * T.x) * ramp(-1.62f, -1.42f, L.x) * mix(0.32f, 1.0f, ramp(-1.35f, -0.35f, L.x)) * (0.75f + 0.6f * soft(noise, q * 0.13f));
    s *= mix(0.2f, 1.0f, ramp(1.0f, 4.0f, length(q - f.eye_time.xz))); // nothing right before the lens
    float4 who = f.seen;
    if (who.w > 0.0f) { // it lies down before whoever is looked at
        float2 g = normalize(f.eye_time.xz - who.xy), v = q - who.xy; float al = dot(v, g), of = abs(dot(v, float2(-g.y, g.x)));
        s *= 1.0f - (0.8f * min(who.w, 1.0f) + 0.17f * saturate(who.w - 1.0f)) * ramp(-0.35f, 0.25f, al) * ramp(who.z * 6.0f, who.z * 1.8f, al) * ramp(who.z * 1.6f + al * 0.12f, who.z * 0.8f, of);
    }
    float a = plant.z * 6.283f, c = cos(a), n = sin(a); float3 p = corner.xyz * s; p = float3(p.x * c + p.z * n, p.y, p.z * c - p.x * n);
    float2 w = wind_at(f, q);
    OnPlant o; o.at = bend(f, root, p, corner.w, w, 1.15f); o.position = f.to_picture * float4(o.at, 1.0f); o.high = corner.w; o.windy = length(w);
    o.normal = normalize(float3(-L.y, 1.0f, -L.z)); o.own_chance = fract(plant.z * 7.13f); o.clouded = cloudy(f, noise, q); return o;
}
fragment half4 grass(OnPlant in [[stage_in]], constant Frame &f [[buffer(1)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 p = in.at, n = in.normal; float r = in.own_chance, h = in.high;
    float t = ramp(-1e-4f, 1e-4f, dot(n, f.sun.xyz) - 0.1f + (r - 0.5f) * 0.1f) * step(0.5f, shaded(f, shade, own, p, n)) * step(in.clouded, 0.56f);
    half low = half(step(h, 0.36f + r * 0.16f)), turned_over = half(step(0.62f, in.windy * (0.75f + 0.5f * r) * h));
    half3 flash = color(f.hour.flash), a = mix(color(f.hour.ground), color(f.hour.root), low), b = mix(color(f.hour.ground2), color(f.hour.root2), low);
    a = mix(a, flash, turned_over); b = mix(b, mix(color(f.hour.ground2), flash, 0.35h), turned_over);
    if (r > 0.95f && h > 0.7f && length(p - f.eye_time.xyz) > 4.5f) { a = color(f.hour.cloud); b = color(f.hour.cloud2); }
    return done(away(f, lamps(f, mix(b, a, half(t)), p, float3(0.0f, 1.0f, 0.0f)), p));
}

// The sky in bands like laid paper, with a disc and a few stars.

struct InSky { float4 position [[position]]; float3 way; };
vertex InSky sky_corner(constant Frame &f [[buffer(1)]], uint id [[vertex_id]]) {
    float2 c = float2(id == 1 ? 3.0f : -1.0f, id == 2 ? 3.0f : -1.0f); InSky o; o.position = float4(c, 1.0f, 1.0f); o.way = f.ahead.xyz + f.across.xyz * c.x + f.upward.xyz * c.y; return o;
}
fragment half4 sky(InSky in [[stage_in]], constant Frame &f [[buffer(1)]]) {
    float3 v = normalize(in.way); float a = fwidth(v.y), band = f.band_disc_pale_go.x, y = v.y + 0.012f * sin(v.x * 7.0f);
    half3 c = color(f.hour.sky), disc = color(f.hour.disc);
    c = mix(c, color(f.hour.high), half(ramp(band * 1.76f + a, band * 1.76f - a, y))); c = mix(c, color(f.hour.mid), half(ramp(band + a, band - a, y)));
    c = mix(c, color(f.hour.low), half(ramp(band * 0.44f + a, band * 0.44f - a, y)));
    float s = acos(clamp(dot(v, f.sun.xyz), -1.0f, 1.0f)), e = min(fwidth(s), 0.01f), R = mix(0.055f, 0.068f, f.hour.dim_moon_heat.y) * f.band_disc_pale_go.y;
    c = mix(c, mix(c, disc, 0.16h), half(ramp(R * 1.7f + e, R * 1.7f - e, s))); c = mix(c, disc, half(ramp(R + e, R - e, s)));
    float dark = ramp(0.45f, 0.8f, f.hour.dim_moon_heat.x);
    if (dark > 0.0f) {
        float2 at = float2(atan2(v.x, v.z) * 46.0f, v.y * 60.0f), g = floor(at), u = at - g - 0.5f;
        float star = step(0.965f, chance(g)) * ramp(0.13f, 0.1f, length(u + (float2(chance(g + 3.0f), chance(g + 5.0f)) - 0.5f) * 0.6f)) * step(band, v.y);
        c = mix(c, disc, half(star * 0.8f * dark));
    }
    return done(c);
}

// Clouds as large as counties: heaps of balls with a flat floor. Each ball is one square that knows it is round.

struct InCloud { float4 position [[position]]; float2 u; float3 middle [[flat]]; float3 x [[flat]]; float3 y [[flat]]; float3 z [[flat]]; float radius [[flat]]; float floor_at [[flat]]; };
/// balls: two rows each. First where the cloud is (round us, how far, how high, how high its floor), then the ball in it.
vertex InCloud cloud_corner(constant Frame &f [[buffer(1)]], const device float4 *balls [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 C = balls[i * 2], B = balls[i * 2 + 1]; float a = C.x + f.band_disc_pale_go.w; float3 t = float3(cos(a), 0.0f, -sin(a)), o = float3(-sin(a), 0.0f, -cos(a)), eye = f.eye_time.xyz;
    InCloud r; r.radius = B.w * (1.0f + 0.02f * sin(f.eye_time.w * 0.3f + B.x));
    r.middle = f.center.xyz + o * (C.y + B.z) + t * B.x; r.middle.y += C.z + B.y;
    r.z = normalize(eye - r.middle); r.x = normalize(cross(float3(0.0f, 1.0f, 0.0f), r.z)); r.y = cross(r.z, r.x);
    r.u = (float2(float(id & 1), float(id >> 1)) * 2.0f - 1.0f) * 1.03f;
    float3 low = f.center.xyz + o * C.y - eye; low.y += C.z + C.w; r.floor_at = low.y / length(low.xz);
    r.position = f.to_picture * float4(r.middle + (r.x * r.u.x + r.y * r.u.y) * r.radius, 1.0f); return r;
}
/// A ball stands nearer than the square it is drawn on, so the GPU may still leave out what is hidden.
struct CloudPixel { half4 color [[color(0)]]; float depth [[depth(less)]]; };
fragment CloudPixel cloud(InCloud in [[stage_in]], constant Frame &f [[buffer(1)]]) {
    float2 u = in.u; float r = length(u), a = fwidth(r), cover = ramp(1.0f, 1.0f - a * 1.5f, r); float3 flat_at = in.x * u.x + in.y * u.y;
    float3 n = flat_at + in.z * sqrt(max(0.0f, 1.0f - r * r)), p = in.middle + n * in.radius, q = in.middle + flat_at * in.radius - f.eye_time.xyz;
    float above = q.y / length(q.xz) - in.floor_at, e = fwidth(above); cover *= ramp(-e, e, above);
    float l = dot(n, f.sun.xyz) - 0.02f + 0.1f * sin(p.x * 0.11f) * sin(p.y * 0.16f + 1.0f), w = fwidth(l);
    half3 c = mix(mix(color(f.hour.cloud2), color(f.hour.cloud), half(ramp(-w, w, l))), color(f.hour.low), half(f.band_disc_pale_go.z));
    float4 at = f.to_picture * float4(p, 1.0f); CloudPixel o; o.color = half4(done(c).xyz, half(cover)); o.depth = at.z / at.w; return o;
}
