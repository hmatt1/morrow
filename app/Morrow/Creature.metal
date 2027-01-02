// Somebody: skin, hair, webs, eyes, puffs, and what belongs to them: an egg and its shell, the flowers of a goodbye. maker/skin.js, hair.js,
// puff.js and egg.js of the web version. What goes into the buffers, and what each number means, is in app/Beasts/DRAWING.md; the numbers of
// every mark are held there against the web version, in Shading.swift.
//
// Buffers: 0 corners, 1 the frame, 2 what moves them (bones, places, eyes, puffs), 3 pieces, 4 what the skin shows. Textures as in Shaders.metal.
// An edge is as wide as a pixel, so it asks its neighbors. That is only defined where all four of them ask. What depends on the piece or on the
// whole creature is the same for all four. Only the face isn't: there all four ask as soon as one of them is on it, and whoever isn't takes nothing
// of the answer. (`quad_any` would say it more plainly, but chips before the A14 don't know it, and iOS 18 runs on them.)
#include "Look.h"

/// It is seen through. And it feels something that shows on its skin: whoever is well doesn't pay for it.
constant bool is_clear [[function_constant(1)]];
constant bool feels [[function_constant(2)]];

// In memory as in Beasts: Corner, Rows, PieceRows, SkinRows, Ribbons.Corner, Seen.Place, EyeLook, EyeNow.
struct BodyCorner { packed_float3 rest; float along; packed_float3 normal; float around; float4 weight; ushort4 bone; float head; uint piece; };
struct Rows { float4 x, y, z; };
struct PieceRows { float4 lit_much, dim_kind, mark_glow, mark_dim_clear, what; };
struct SkinRows { float4 head, mouth, bare_plate, bare_dim_blush, ink_nose, bands_spot_torn_teeth, fade_green_cold_sneeze, ribs_torn_sore_leg, lips_snow; Rows wound; };
struct RibbonCorner { float along, around; uint piece; };
struct Placed { packed_float3 at, normal; };
struct EyeLook { float4 pupil, iris, skin, skin_dim; };
struct EyeNow { float4 x, y, z, at, lid, gaze; };

inline float3 moved(Rows m, float4 p) { return float3(dot(m.x, p), dot(m.y, p), dot(m.z, p)); }

// Corners.

struct OnBody { float4 position [[position]]; float3 at, normal, rest; float along, around, head; uint piece [[flat]]; };

inline float3 by_bones(const device Rows *bones, BodyCorner c, float4 p) {
    float3 o = float3(0.0f); for (int i = 0; i < 4; i++) { float w = c.weight[i]; if (w > 0.0f) o += w * moved(bones[c.bone[i]], p); } return o;
}
vertex OnBody skin_corner(const device BodyCorner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device Rows *bones [[buffer(2)]], uint id [[vertex_id]]) {
    BodyCorner c = corners[id]; OnBody o; o.rest = float3(c.rest); o.at = by_bones(bones, c, float4(o.rest, 1.0f)); o.normal = by_bones(bones, c, float4(float3(c.normal), 0.0f));
    o.along = c.along; o.around = c.around; o.head = c.head; o.piece = c.piece; o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
/// Hair and webs: they come as they stand in the world.
vertex OnBody ribbon_corner(const device RibbonCorner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device Placed *places [[buffer(2)]], uint id [[vertex_id]]) {
    RibbonCorner c = corners[id]; Placed p = places[id]; OnBody o; o.at = float3(p.at); o.normal = float3(p.normal); o.rest = float3(0.0f);
    o.along = c.along; o.around = c.around; o.head = 0.0f; o.piece = c.piece; o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
vertex float4 skin_shadow(const device BodyCorner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], const device Rows *bones [[buffer(2)]], uint id [[vertex_id]]) {
    BodyCorner c = corners[id]; return f.to_own * float4(by_bones(bones, c, float4(float3(c.rest), 1.0f)), 1.0f);
}
vertex float4 ribbon_shadow(constant Frame &f [[buffer(1)]], const device Placed *places [[buffer(2)]], uint id [[vertex_id]]) { return f.to_own * float4(float3(places[id].at), 1.0f); }

// Marks. u is how far along its piece a pixel is, v is 1 on the upper side and -1 below, m how much is marked.

/// An edge where x jumps, or is much steeper than the edge: its width w is said by whoever knows better.
inline float edge_of(float x, float w) { return ramp(-w, w, x); }
/// Chance with three numbers, of whole numbers only: `hash` in Motion.swift of Beasts.
inline float3 chance3(float3 p) {
    uint3 q = uint3(int3(floor(p * 256.0f + 0.5f))) * uint3(1597334677u, 3812015801u, 2798796415u);
    uint n = (q.x ^ q.y ^ q.z) * 1597334677u; n ^= n >> 15;
    uint3 o = n * uint3(2246822519u, 3266489917u, 668265263u); o ^= o >> 13; return float3(o >> 8) / 16777216.0f;
}
/// How far it is to the nearest of many points, one in each cube of space.
inline float cell(float3 p) {
    float3 i = floor(p), q = p - i; float d = 9.0f;
    for (int x = -1; x < 2; x++) for (int y = -1; y < 2; y++) for (int z = -1; z < 2; z++) { float3 g = float3(float(x), float(y), float(z)), r = g + 0.2f + 0.6f * chance3(i + g) - q; d = min(d, dot(r, r)); }
    return sqrt(d);
}
inline float saddle(float u, float v, float m) { return v - 1.05f + m * 1.5f - 0.2f * sin(u * 17.0f) - 3.0f * max(0.0f, 0.1f - u) - 4.0f * max(0.0f, u - 0.84f); }
/// The game's own marking, one line without jumps: at 0 bands, which fall into rows of spots until .5, and grow together to one patch at 1.
/// On something flat the patch lies in the middle, like an eye on a wing.
inline float one_line(float u, float around, float m, float kind, float bands) {
    bool sheet = kind > 9.5f; float v = clamp(around, -1.0f, 1.0f), g = (kind - (sheet ? 10.0f : 8.0f)) / 0.98f, far = sheet ? v * 0.5f + 0.5f : acos(v) / 3.1416f;
    float s = u * bands + 0.16f * v, w = abs(fract(s) - 0.5f) * 2.0f, broken = ramp(0.06f, 0.46f, g), ring = floor(s), q = far * 3.4f + 0.5f * (ring - 2.0f * floor(ring / 2.0f)) + 0.25f, z = abs(fract(q) - 0.5f) * 2.0f;
    float spots = 0.22f + 0.5f * m + broken * (0.14f + 0.3f * (chance3(float3(ring, floor(q), 7.0f)).x - 0.5f)) - sqrt(w * w + z * z * broken * broken * 1.15f);
    float patch = sheet ? 0.16f + 0.5f * m - length(float2((u - 0.62f) * 1.25f, v * 0.55f)) : saddle(u, v, m), one = ramp(0.52f, 0.98f, g);
    float k = edge_of(mix(spots, patch, one), mix(fwidth(s) * 1.1f + broken * fwidth(far) * 3.0f + 1e-4f, fwidth(patch) * 0.75f + 1e-4f, one));
    if (sheet) return k * edge(u - 0.1f);
    return k * mix(edge(v + 0.15f + 0.25f * broken + m * 0.9f) * edge(0.16f + m * 1.7f + 1.1f * broken - u) * step(0.045f, u), 1.0f, step(0.999f, one));
}
/// 1 where skin has its second color. Which kind there is belongs to the piece.
inline float marked(OnBody in, float m, float kind, float bands, float spot) {
    if (m < 0.035f) return 0.0f;
    float u = in.along, v = in.around; if (kind > 7.5f) return one_line(u, v, m, kind, bands);
    switch (int(kind + 0.5f)) {
    case 1: { float s = u * bands + 0.16f * v, w = abs(fract(s) - 0.5f) * 2.0f; return edge_of(0.22f + m * 0.5f - w, fwidth(s) * 1.6f + 1e-4f) * edge(v + 0.15f + m * 0.9f) * edge(0.16f + m * 1.7f - u) * step(0.045f, u); } // bands
    case 2: return edge(saddle(u, v, m));
    case 3: return edge(m * 0.5f + 0.06f - cell(in.rest / spot)) * edge(v + 0.35f + m) * step(u, 0.97f); // spots
    case 4: return edge(u - 1.0f + m * 0.62f); // a sock
    case 5: return edge(u - 1.0f + m + 0.05f * (abs(fract(v * 2.4f) - 0.5f) * 4.0f - 1.0f)); // a jagged tip
    case 6: { // ribs of a leaf, and a ring like an eye
        float a = edge(0.05f + 0.1f * m - abs(fract(v * 2.5f) - 0.5f)) * edge(u - 0.16f) * edge(0.93f - u) * edge(0.94f - abs(v));
        if (m > 0.3f) { float r = length(float2((u - 0.66f) * 1.5f, v * 0.62f)); a = max(a, edge(0.1f + 0.2f * m - r)) - edge(0.035f + 0.1f * m - r); }
        if (m > 0.1f) a = max(a, edge(u - 0.93f + 0.12f * m));
        return a;
    }
    case 7: return max(edge(u - 0.97f + m * 0.42f), edge(abs(v) - 1.04f + m * 0.5f) * step(0.08f, u)); // a rim
    default: return 0.0f;
    }
}

// What is painted on it. a is its color in the light, b that out of it.

struct Tones { half3 a, b; };
inline Tones over(Tones t, half3 a, half3 b, float k) { t.a = mix(t.a, a, half(k)); t.b = mix(t.b, b, half(k)); return t; }

/// A pale face in a dark coat, with a peak of hair in its middle; or red cheeks. h is where on the head it is.
inline Tones face(Tones t, float3 h, float ahead, constant SkinRows &s) {
    if (s.bare_plate.w > 0.5f) {
        float y = h.y + 0.12f, x = h.x, e = 1.0f - x * x / 0.72f - y * y / (y > 0.0f ? 0.42f : 1.6f) - 0.22f * max(0.0f, 0.5f - abs(x) * 2.2f) * step(0.0f, y);
        t = over(t, color(s.bare_plate), color(s.bare_dim_blush), edge(e) * ahead);
    }
    if (s.bare_dim_blush.w > 0.5f) t = over(t, mix(t.a, half3(1.0h, 0.42h, 0.34h), 0.5h), mix(t.b, half3(0.8h, 0.2h, 0.3h), 0.4h), edge(0.17f - length(float2(abs(h.x) - 0.66f, h.y + 0.3f))) * ahead);
    return t;
}
/// Its nose, then its mouth: a line that bends with how it feels, and opens into a dark maw with a tongue and, if it has any, teeth.
inline Tones mouth(Tones t, float3 m, float here, constant SkinRows &s) {
    half3 ink = color(s.ink_nose); float wide = s.lips_snow.x, open = s.lips_snow.y, smile = s.lips_snow.z;
    if (s.ink_nose.w > 0.5f) { float2 e = float2(m.x / 0.46f, (m.y - 0.42f) / 0.33f); t = over(t, ink, ink * 0.6h, edge(1.0f - dot(e, e)) * step(0.0f, m.z) * here); }
    float q = atan2(m.x, max(m.z + 0.6f, 0.02f)) / wide, y0 = -0.34f + smile * (q * q - 0.35f) * 0.5f, y1 = y0 - open * max(0.0f, 1.0f - q * q) * 1.15f, across = step(abs(q), 1.0f) * step(-0.9f, m.z) * here;
    float lip = edge((0.055f + 0.02f * wide) * (1.1f - 0.5f * abs(q)) - abs(m.y - y0)) * across, inside = edge(y0 - m.y) * edge(m.y - y1) * across * step(0.02f, open);
    half3 maw = half3(0.105h, 0.012h, 0.05h); t = over(t, maw, maw, inside);
    t = over(t, half3(0.74h, 0.09h, 0.16h), half3(0.4h, 0.03h, 0.12h), inside * edge(y1 + 0.42f * open - m.y - 0.3f * q * q));
    if (s.bands_spot_torn_teeth.w > 0.5f && open > 0.05f) {
        float z = abs(fract(q * 4.5f * wide + 0.5f) - 0.5f) * 2.0f, g = 0.34f * min(1.0f, open * 2.0f);
        t = over(t, half3(1.0h, 0.9h, 0.72h), half3(0.72h, 0.5h, 0.5h), inside * max(edge(m.y - y0 + g * (1.0f - z)), edge(y1 + g * 0.8f * z - m.y)));
    }
    return over(t, ink * 0.5h, ink * 0.4h, lip * (1.0f - inside));
}
/// The warnings, each where the game says that it shows: ribs, a green face, blue ends and frost, a red nose, a sore foot, tears in its skin.
inline Tones signs(Tones t, OnBody in, float3 n, float3 h, float3 m, bool on_head, float what, constant SkinRows &s, texture2d<float> noise) {
    bool trunk = abs(what - 1.5f) < 0.3f, leg = what > 2.6f; float u = in.along, v = in.around, head = on_head ? 1.0f : 0.0f;
    float green = s.fade_green_cold_sneeze.y, cold = s.fade_green_cold_sneeze.z, sneeze = s.fade_green_cold_sneeze.w, ribs = s.ribs_torn_sore_leg.x, torn = s.ribs_torn_sore_leg.y, sore = s.ribs_torn_sore_leg.z, which = s.ribs_torn_sore_leg.w;
    if (ribs > 0.01f && trunk) {
        float q = u * 13.0f + 0.6f * v, r = (0.5f - abs(fract(q) - 0.5f)) * 2.0f, k = edge_of(0.42f * ribs - r, fwidth(q) * 2.0f + 1e-4f) * edge(u - 0.24f) * edge(0.72f - u) * edge(0.52f - v) * edge(v + 0.72f) * (1.0f - head);
        t.a = mix(t.a, t.b * 0.92h, half(k)); t.b = mix(t.b, t.b * 0.5h, half(k));
    }
    if (green > 0.01f) t = over(t, half3(0.60h, 0.74h, 0.34h), half3(0.27h, 0.45h, 0.25h), edge(h.z + 0.25f + 0.3f * h.y) * edge(0.72f - h.y) * green * 0.88f * head);
    if (cold > 0.01f) {
        float ends = mix(leg ? edge(u - 0.5f) : trunk ? 0.0f : edge(u - 0.55f), edge(1.25f - length(m)), head);
        t = over(t, half3(0.36h, 0.66h, 0.90h), half3(0.12h, 0.32h, 0.62h), ends * cold * 0.8f);
        t = over(t, t.a * half3(0.55h, 0.78h, 1.0h) + half3(0.05h, 0.12h, 0.22h), t.b * half3(0.5h, 0.7h, 1.0h) + half3(0.02h, 0.05h, 0.16h), cold * 0.55f);
        t = over(t, half3(0.80h, 0.92h, 1.0h), half3(0.45h, 0.66h, 0.90h), edge(n.y * (0.8f + 0.4f * soft(noise, in.at.xz * 9.0f + in.at.y * 7.0f)) - 1.25f + 0.5f * cold) * step(0.4f, cold) * (1.0f - head));
    }
    if (sneeze > 0.01f) t = over(t, half3(0.95h, 0.16h, 0.17h), half3(0.6h, 0.05h, 0.14h), edge(1.02f - length((m - float3(0.0f, 0.34f, 0.1f)) * float3(1.0f, 1.1f, 0.8f))) * sneeze * head);
    if (sore > 0.01f) {
        float k = which < 0.0f ? (trunk ? edge(0.055f - abs(u - 0.46f)) : 0.0f) : leg && abs(what - 3.0f - which) < 0.5f ? edge(u - 0.3f) : 0.0f;
        t = over(t, half3(0.93h, 0.13h, 0.13h), half3(0.55h, 0.03h, 0.12h), k * sore);
    }
    if (torn > 0.01f && !leg) { // through fur, shell and all there is, but for the face
        float3 w = moved(s.wound, float4(in.at, 1.0f)); float r = length(w.xy), g = atan2(-w.x, w.y) - 0.62f, q = w.z - 0.2f * g, high = 0.21f * (1.0f - g * g / s.bands_spot_torn_teeth.z) * torn, d = 9.0f;
        for (int i = -1; i < 2; i++) d = min(d, abs(q - float(i) * 0.64f) - high * (1.0f - 0.18f * abs(float(i))));
        float k = step(0.0f, high) * step(0.3f, r) * step(r, 2.4f) * (on_head && h.z > 0.1f ? 0.0f : 1.0f);
        t = over(t, half3(1.0h, 0.88h, 0.76h), half3(0.84h, 0.56h, 0.54h), edge(0.1f - d) * k); t = over(t, half3(0.84h, 0.05h, 0.09h), half3(0.50h, 0.01h, 0.10h), edge(-d) * k);
    }
    return t;
}

inline half most(half3 c) { return max(c.x, max(c.y, c.z)); }
/// Old and pale: lighter, and of its own hue still. Never gray.
inline half3 paled(half3 c, float fade) { return mix(c, c * 0.46h + c / max(most(c), 0.012h) * 0.26h + half3(0.15h, 0.135h, 0.125h), half(fade * 0.9f)); }
/// Snow that lies on what looks up. much: how much there is of it in this country, and still on it.
inline half3 snowed(constant Frame &f, half3 c, float up, float t, float much) {
    half3 w = mix(half3(0.50h, 0.62h, 0.84h), half3(0.94h, 0.95h, 0.96h), half(t)); return mix(c, mix(w, w * color(f.hour.veil) * 1.05h, half(f.hour.dim_moon_heat.x * 0.8f)), half(edge(up - 1.32f + 0.55f * much)));
}

/// Somebody who is only an echo is of stone: little is left of their own colors (Kit/Echo.swift).
inline half3 stony(constant Frame &f, half3 c, float t) { return mix(c, mix(color(f.statue2), color(f.statue), half(t)), half(f.statue2.w)); }

fragment half4 skin(OnBody in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], constant PieceRows *pieces [[buffer(3)]], constant SkinRows &s [[buffer(4)]],
                    texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    constant PieceRows &piece = pieces[in.piece]; float3 p = in.at, n = normalize(in.normal); if (!front) n = -n;
    Tones t; t.a = color(piece.lit_much); t.b = color(piece.dim_kind); float kind = piece.dim_kind.w, k = marked(in, piece.lit_much.w, kind, s.bands_spot_torn_teeth.x, s.bands_spot_torn_teeth.y);
    bool on_head = in.head > 0.5f, near_head = in.head + fwidth(in.head) * 1.5f > 0.5f; float here = on_head ? 1.0f : 0.0f; float3 h = (in.rest - s.head.xyz) / s.head.w, m = (in.rest - s.mouth.xyz) / s.mouth.w;
    if (near_head) { // no marks on a face
        float ahead = step(0.05f, h.z), bare = kind > 7.5f ? 1.0f - edge(h.z - 0.05f - 0.5f * max(0.0f, h.y - 0.3f)) : 1.0f - ahead * step(h.y, 0.75f);
        k *= mix(1.0f, bare, here); t = face(t, h, ahead * here, s);
    }
    t = over(t, color(piece.mark_glow), color(piece.mark_dim_clear), k);
    if (feels) t = signs(t, in, n, h, m, on_head, piece.what.x, s, noise);
    if (near_head && s.lips_snow.x > 0.0f) t = mouth(t, m, here, s);

    float l = tone(f, noise, shade, own, p, n, 0.08f); half dim = half(f.hour.dim_moon_heat.x); half3 c = mix(t.b, t.a, half(l)); if (feels) c = paled(c, s.fade_green_cold_sneeze.x);
    c = night(f, c, l);
    // Nobody is darker than the night round them: what is nearly black keeps its hue and gets lighter.
    c += c / max(most(c), 0.004h) * 0.12h * dim * half(ramp(0.045f, 0.008f, float(dot(c, half3(0.3h, 0.6h, 0.1h)))) * (0.45f + 0.55f * l));
    if (s.lips_snow.w > 0.02f) c = mix(snowed(f, c, n.y * (0.8f + 0.3f * soft(noise, p.xz * 5.0f)), l, s.lips_snow.w), c, half(here));
    c = lamps(f, noise, stony(f, c, l), p, n); c = mix(c, t.a * 1.25h + 0.06h, half((1.0f - f.statue2.w) * piece.mark_glow.w * ramp(0.1f, 0.6f, float(dim))));
    half4 o = done(away(f, noise, c, p)); if (is_clear) o.w = half(min(1.0f, mix(0.86f, 0.42f, piece.mark_dim_clear.w) + 0.3f * edge(in.along - 0.97f) + 0.25f * k)); return o;
}

// Eyes: a low dome each, all of them in one call. Everything on it is painted: iris, pupil, one light, and the lid, which is the skin round it.

struct OnEye { float4 position [[position]]; float3 at, normal; float2 q; uint which [[flat]]; };
vertex OnEye eye_corner(const device float3 *dome [[buffer(0)]], constant Frame &f [[buffer(1)]], const device EyeNow *eyes [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    EyeNow e = eyes[i]; float3 p = dome[id]; OnEye o; o.at = e.x.xyz * p.x + e.y.xyz * p.y + e.z.xyz * p.z + e.at.xyz; o.normal = e.x.xyz * p.x + e.y.xyz * p.y + e.z.xyz * (p.z * 2.4f);
    o.q = p.xy; o.which = i; o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
fragment half4 eye(OnEye in [[stage_in]], constant Frame &f [[buffer(1)]], const device EyeNow *eyes [[buffer(2)]], constant EyeLook *looks [[buffer(3)]], constant SkinRows &s [[buffer(4)]],
                   texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    constant EyeLook &e = looks[in.which]; float4 lid = eyes[in.which].lid, gaze = eyes[in.which].gaze; float2 q = in.q; float x2 = q.x * q.x, r0 = length(q), fade = s.fade_green_cold_sneeze.x; float3 n = normalize(in.normal);
    float up = mix(-0.25f, 1.15f, lid.x) + lid.y * q.x - 0.22f * x2, low = max(mix(-1.15f, -0.05f, lid.z) + 0.28f * x2, mix(-1.3f, 0.2f, lid.w) - 0.85f * lid.w * x2), open = edge(up - q.y) * edge(q.y - low);
    // Its pupil, from a slit to one that fills it; and white round the iris, if there is any.
    float2 g = q - gaze.xy * 0.34f; float like = e.skin.w, white = e.skin_dim.w, ring = 1.03f - 0.44f * white, slit = ramp(0.42f, 0.04f, like) * step(0.0f, like);
    float wide = like < 0.0f ? e.pupil.w * gaze.z : mix(0.36f, 0.82f, ramp(0.3f, 1.0f, like)) * mix(1.0f, gaze.z, 1.0f - 0.4f * slit) * min(1.0f, ring), r = length(g * float2(mix(1.0f, 2.7f, slit), 0.92f * mix(1.0f, 0.5f, slit)));
    half3 iris = color(e.iris), pupil = color(e.pupil), cream = half3(1.0h, 0.96h, 0.86h), c = mix(iris, pupil, half(edge(wide - r))); c = mix(c, pupil * 0.5h, half(edge(wide * 0.72f - r)));
    if (white > 0.02f) c = mix(half3(1.0h, 0.95h, 0.84h), c, half(edge(ring - length(g * float2(1.0f, 0.92f)))));
    // The shadow of its lid, the night, one light and a small one, and what glows.
    c = night(f, mix(c, c * half3(0.62h, 0.55h, 0.7h), half(edge(q.y - up + 0.24f) * 0.8f)), 0.9f); c = mix(c, cream, half(edge(0.2f - length(g - float2(-0.27f, 0.33f))))); c = mix(c, mix(c, cream, 0.45h), half(edge(0.09f - length(g - float2(0.26f, -0.3f)))));
    c = mix(c, max(c, iris * 1.2h), half(e.iris.w * ramp(0.1f, 0.6f, f.hour.dim_moon_heat.x) * edge(r - wide))); c = mix(c, paled(c, fade), 0.35h);
    // The lid, and its line.
    float t = tone(f, noise, shade, own, in.at, n, 0.08f); half3 skin = night(f, paled(mix(color(e.skin_dim), color(e.skin), half(t)), fade), t);
    float line = edge(0.075f + 0.05f * (1.0f - lid.x) - abs(q.y - up)) * step(abs(q.x), 0.97f) + edge(0.075f - abs(q.y - low)) * step(0.3f, lid.w) * step(r0, 0.98f) + edge(r0 - 0.955f) * open;
    return done(away(f, noise, lamps(f, noise, stony(f, mix(mix(skin, c, half(open)), half3(0.035h, 0.018h, 0.045h), half(saturate(line))), t), in.at, n), in.at));
}

// Small clouds of paper: breath in the cold, a sigh, a sneeze. Each is a disc that looks at us, cut as one, so that nothing has to be thrown away.

struct OnPuff { float4 position [[position]]; float2 u; };
vertex OnPuff puff_corner(constant Frame &f [[buffer(1)]], const device float4 *puffs [[buffer(2)]], uint id [[vertex_id]], uint i [[instance_id]]) {
    float4 c = puffs[i]; float a = float(id / 3 + (id % 3 == 2 ? 1 : 0)) * (6.2831853f / 24.0f); OnPuff o; o.u = id % 3 == 0 ? float2(0.0f) : float2(cos(a), sin(a));
    o.position = f.to_picture * float4(c.xyz + (normalize(f.across.xyz) * o.u.x + normalize(f.upward.xyz) * o.u.y) * c.w, 1.0f); return o;
}
fragment half4 puff(OnPuff in [[stage_in]], constant Frame &f [[buffer(1)]]) {
    return done(mix(color(f.hour.cloud2), mix(color(f.hour.cloud), half3(1.0h), 0.35h), half(step(-0.35f, in.u.y + 0.35f * in.u.x))));
}

// An egg, whole or in pieces. Its pieces are cut out of the same shape, so the same blots lie on them; inside it is pale.

struct ShellCorner { packed_float3 rest; float inside; packed_float3 normal; float spare; };
/// shell: Egg.Shell of Beasts. more: how much snow lies here, how many cracks it has, and whether the eye in it is shut. hole: how far round and how high somebody looks out, how
/// wide that is, how far they have come up. look: where to. spot: where it has been tapped, two in each (Eggs.swift).
struct EggRows { Rows place; float4 lit, dim, blot, blot_dim, high_seed_much_crack, more, hole, look; float4 spot[6]; };
struct OnEgg { float4 position [[position]]; float3 at, normal, rest; float inside [[flat]]; };
vertex OnEgg egg_corner(const device ShellCorner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], constant EggRows &e [[buffer(2)]], uint id [[vertex_id]]) {
    ShellCorner c = corners[id]; OnEgg o; o.rest = float3(c.rest); o.at = moved(e.place, float4(o.rest, 1.0f)); o.normal = moved(e.place, float4(float3(c.normal), 0.0f)); o.inside = c.inside; o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
vertex float4 egg_shadow(const device ShellCorner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], constant EggRows &e [[buffer(2)]], uint id [[vertex_id]]) { return f.to_own * float4(moved(e.place, float4(float3(corners[id].rest), 1.0f)), 1.0f); }
/// A zigzag from -1 to 1, and a number that looks like chance.
inline float saw(float x) { return abs(fract(x) - 0.5f) * 4.0f - 1.0f; }
inline float lot(float x) { return fract(sin(x) * 437.585f); }
/// A place on the shell, as far from a spot there as on paper: x round the egg and y up, in shares of its height. z: how far off it really is.
inline float3 from_spot(float3 q, float2 s) {
    float y = s.y * 2.0f - 1.0f, w = 0.39f * (1.0f - 0.17f * y - 0.05f * y * y) * sqrt(max(0.0f, 1.0f - y * y)); float3 v = q - float3(sin(s.x) * w, s.y, cos(s.x) * w); return float3(v.x * cos(s.x) - v.z * sin(s.x), v.y, length(v));
}
/// Cracks run out from wherever it was tapped, in zigzags that fork: each further than the one before, and every tap drives the older ones on. Below 0 in one of them. n: how many,
/// the last of them only as far as it has come.
inline float cracked(float3 q, constant EggRows &e, float n) {
    float d = 0.04f; // never more, so that nothing jumps where one of them ends
    for (int i = 0; i < 12; i++) {
        float age = n - float(i); if (age <= 0.0f) break; float4 two = e.spot[i / 2]; float2 s = i % 2 == 0 ? two.xy : two.zw;
        float far = (0.13f + 0.012f * float(i)) * min(1.0f, age) + 0.016f * max(0.0f, age - 1.0f); float3 v = from_spot(q, s); if (v.z > far * 1.1f) continue;
        float r = length(v.xy), h = lot(s.x * 9.17f + s.y * 47.3f + float(i) * 3.1f), m = 3.0f + floor(h * 2.99f), x = (atan2(v.y, v.x) + h * 6.28318f) / 6.28318f * m, k = floor(x + 0.5f), g = lot((k - m * floor(k / m)) * 12.9f + h * 78.2f + 1.0f);
        float long_ = far * (0.5f + 0.5f * g), across = (x - k) * 6.28318f / m * r + saw(r * 17.0f + g * 7.0f) * min(r * 0.3f, 0.013f), wide = (0.0062f + 0.0005f * min(age, 8.0f)) * (1.0f - r / long_) + 0.0014f;
        if (r < long_) { d = min(d, abs(across) - wide); float on = r - long_ * 0.42f; if (on > 0.0f) d = min(d, abs(across + on * (g > 0.5f ? 0.66f : -0.66f)) - wide * 0.75f); }
        d = min(d, r - 0.007f - 0.004f * min(1.0f, age));
    }
    return d;
}
fragment half4 egg(OnEgg in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], constant EggRows &e [[buffer(2)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 n = normalize(in.normal), q = in.rest / e.high_seed_much_crack.x; if (!front) n = -n;
    float u = atan2(q.x, q.z), seed = e.high_seed_much_crack.y, crack = e.high_seed_much_crack.w;
    float blot = soft(noise, float2(u * 1.1f + seed, q.y * 3.4f + seed)) * 0.7f + soft(noise, float2(u * 2.3f - seed, q.y * 7.0f)) * 0.3f, k = max(edge(e.high_seed_much_crack.z - blot), edge(q.y - 0.82f + 0.05f * sin(u * 5.0f + seed)));
    Tones t; t.a = color(e.lit); t.b = color(e.dim); t = over(t, color(e.blot), color(e.blot_dim), k);
    float z = 0.58f + 0.035f * (abs(fract(u * 2.4f) - 0.5f) * 4.0f - 1.0f); float torn = edge(0.006f + 0.014f * crack - abs(q.y - z)) * step(abs(u), 3.3f * crack) * step(0.02f, crack); if (e.more.y > 0.0f) torn = max(torn, edge(-cracked(q, e, e.more.y))); half glows = e.more.z > 0.0f && dot(t.a, half3(0.3h, 0.6h, 0.1h)) < 0.08h ? 1.0h : 0.0h; // on a dark shell nobody would see it, so there it is light
    t = over(t, mix(half3(0.04h, 0.015h, 0.05h), half3(1.0h, 0.62h, 0.2h), glows), mix(half3(0.02h, 0.008h, 0.03h), half3(0.95h, 0.4h, 0.1h), glows), torn);
    if (in.inside > 0.5f) { t.a = half3(1.0h, 0.9h, 0.74h); t.b = half3(0.74h, 0.42h, 0.36h); }
    float l = tone(f, noise, shade, own, in.at, n, 0.08f); half3 c = night(f, mix(t.b, t.a, half(l)), l);
    // A piece of it is gone, and somebody looks out: dark in there, the edge of the shell pale, and one large eye that goes after whoever taps.
    if (e.hole.z > 0.001f && in.inside < 0.5f) {
        float3 v = from_spot(q, e.hole.xy); float R = e.hole.z, here = step(v.z, R * 1.6f); // without an if: `edge` has to know its neighbours
        {
            float a = atan2(v.y, v.x) / 6.28318f, r = length(v.xy), rim = R * (1.0f + 0.13f * saw(a * 5.0f + 0.3f) + 0.07f * saw(a * 8.0f + 0.7f)), thick = 0.014f + 0.012f * saturate(dot(v.xy, float2(0.6f, -0.8f)) / max(r, 1e-4f));
            half3 deep = color(e.dim) * 0.16h + half3(0.02h, 0.006h, 0.03h); bool light = dot(color(e.lit), half3(0.3h, 0.6h, 0.1h)) > dot(color(e.blot), half3(0.3h, 0.6h, 0.1h)); half3 face = mix(light ? color(e.dim) : color(e.blot_dim), light ? color(e.lit) : color(e.blot), 0.55h);
            float up = e.hole.w; float2 p = v.xy / R - float2(0.1f * e.look.x, -1.5f * (1.0f - up) + 0.06f * e.look.y); half3 c_in = mix(deep, face, half(edge(1.02f - length((p + float2(0.0f, 0.34f)) * float2(0.92f, 1.0f)))));
            float2 o = p - float2(0.07f * e.look.x, 0.05f * e.look.y); float shut = e.more.z, eye = length(o * float2(1.0f, 1.0f + 9.0f * shut)) - 0.47f; c_in = mix(c_in, half3(0.035h, 0.018h, 0.05h), half(edge(-eye)));
            float2 s = o - float2(-0.15f + 0.05f * e.look.x, 0.17f + 0.04f * e.look.y); c_in = mix(c_in, half3(1.0h, 0.98h, 0.92h), half(edge(0.13f - length(s)) * (1.0f - shut))); c_in = mix(c_in, half3(1.0h, 0.98h, 0.92h), half(edge(0.055f - length(o - float2(0.16f, -0.17f))) * (1.0f - shut)));
            c_in = night(f, c_in, l); half3 pale = night(f, mix(half3(0.74h, 0.42h, 0.36h), half3(1.0h, 0.9h, 0.74h), half(l)), l); if (up < 0.0f) c_in = pale * 0.86h; // it has come out: one sees through to whatever is pale behind it
            c = mix(c, mix(pale, c_in, half(edge(rim - thick - r))), half(edge(rim - r) * here));
        }
    }
    if (e.more.x > 0.02f) c = snowed(f, c, n.y * (0.8f + 0.3f * soft(noise, in.at.xz * 5.0f)), l, e.more.x);
    return done(away(f, noise, lamps(f, noise, c, in.at, n), in.at));
}

// The flowers that come up where somebody lay. high: how high on its stalk a corner is, for the wind.

struct FlowerCorner { packed_float3 at, normal, lit, dim; float high; };
struct OnFlower { float4 position [[position]]; float3 at, normal; half3 lit [[flat]]; half3 dim [[flat]]; };
inline float3 swaying(constant Frame &f, FlowerCorner c) { float3 p = float3(c.at); float t = f.eye_time.w; return p + float3(0.07f * c.high * sin(t * 1.4f + p.x * 2.1f + p.z), 0.0f, 0.04f * c.high * sin(t * 1.1f + p.x)); }
vertex OnFlower flower_corner(const device FlowerCorner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], uint id [[vertex_id]]) {
    FlowerCorner c = corners[id]; OnFlower o; o.at = swaying(f, c); o.normal = float3(c.normal); o.lit = half3(float3(c.lit)); o.dim = half3(float3(c.dim)); o.position = f.to_picture * float4(o.at, 1.0f); return o;
}
vertex float4 flower_shadow(const device FlowerCorner *corners [[buffer(0)]], constant Frame &f [[buffer(1)]], uint id [[vertex_id]]) { return f.to_own * float4(swaying(f, corners[id]), 1.0f); }
fragment half4 flower(OnFlower in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(1)]], texture2d<float> noise [[texture(0)]], depth2d<float> shade [[texture(3)]], depth2d<float> own [[texture(4)]]) {
    float3 n = normalize(in.normal); if (!front) n = -n;
    float t = tone(f, noise, shade, own, in.at, n, -0.05f); return done(away(f, noise, lamps(f, noise, night(f, mix(in.dim, in.lit, half(t)), t), in.at, n), in.at));
}
