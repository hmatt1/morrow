// What the countries' shaders share beyond the look itself: things, plants of any shape, still water. Kit/Setting.swift in the core says which function
// draws what, and Scenes.swift hands over what they ask for:
//
// Buffers: 0 corners, 1 the frame, 2 plants or the entries of a list, 3 where among the plants a square begins, 4 what the country tells its shaders.
// Textures: 0 noise, 1 land (height and slopes), 2 tracks (pressed, worn), 3 shadow of the country, 4 shadow of who lives there, 7 the mirror, 8 the lines on
// ground that remembers them (Sheet.swift).
#pragma once
#include "../Look.h"

/// Anything that stands still. mark: in place of a color it may say which of several it is, or where on it a corner lies.
struct OnThing { float4 position [[position]]; float3 at, normal; float3 mark; };

/// The two tones of a surface, in the small lights and the air. a in the light, b out of it. edge_at: where on the form the edge between them runs.
inline half4 two_tones(constant Frame &f, texture2d<float> noise, depth2d<float> shade, depth2d<float> own, float3 p, float3 n, half3 a, half3 b, float edge_at) {
    float t = tone(f, noise, shade, own, p, n, edge_at); return done(away(f, noise, lamps(f, noise, mix(b, a, half(t)), p, n), p));
}
/// The same for what has a color of its own, which the night takes back a little.
inline half4 two_tones_at_night(constant Frame &f, texture2d<float> noise, depth2d<float> shade, depth2d<float> own, float3 p, float3 n, half3 a, half3 b, float edge_at) {
    float t = tone(f, noise, shade, own, p, n, edge_at); return done(away(f, noise, lamps(f, noise, night(f, mix(b, a, half(t)), t), p, n), p));
}

// Plants.

struct OnSprout { float4 position [[position]]; float3 at; float high, kind; float windy [[flat]]; float3 normal [[flat]]; float own_chance [[flat]]; float clouded [[flat]]; };
/// Where a plant stands: x and z, the land there (height, slopes), what feet have done to it (pressed, worn), and its root.
struct Ground { float2 q; float4 land, track; float3 root; };
inline Ground ground_at(constant Frame &f, texture2d<float> land, texture2d<float> tracks, float4 plant) {
    Ground g; g.q = plant.xy; float2 uv = g.q / f.drift_world_fear.z + 0.5f; g.land = land.sample(once, uv, level(0.0f)); g.track = tracks.sample(once, uv, level(0.0f)); g.root = float3(g.q.x, g.land.x, g.q.y); return g;
}
/// A corner of a plant. plant: x, z, turn 0..1, size. corner: from its root, with its height and part in one number (`Sprout` in Growth.swift). size: how
/// large it has become at this place. give: how soft it is. lane: it is so high that it also makes way at the sides of whoever is looked at.
inline OnSprout sprout(constant Frame &f, texture2d<float> noise, Ground g, float4 plant, float4 corner, float size, float give, bool lane) {
    float3 hand = finger_at(f, g.q); float2 w = wind_at(f, g.q) + hand.xy;
    float s = size * (1.0f - 0.5f * hand.z) * mix(0.2f, 1.0f, ramp(1.0f, 4.0f, length(g.q - f.eye_time.xz))); // nothing right before the lens
    float4 who = f.seen;
    if (who.w > 0.0f) { // it lies down before whoever is looked at
        float2 w = normalize(f.eye_time.xz - who.xy), v = g.q - who.xy; float al = dot(v, w), of = abs(dot(v, float2(-w.y, w.x)));
        s *= 1.0f - (0.8f * min(who.w, 1.0f) + 0.17f * saturate(who.w - 1.0f)) * ramp(-0.35f, 0.25f, al) * ramp(who.z * 6.0f, who.z * 1.8f, al) * ramp(who.z * 1.6f + al * 0.12f, who.z * 0.8f, of);
        if (lane) s *= 1.0f - ramp(who.z * 0.3f, who.z * 0.9f, al) * ramp(who.z * 1.5f + 0.3f, who.z * 1.1f, of);
    }
    float part = floor(corner.w * 0.25f), high = corner.w - part * 4.0f, a = plant.z * 6.283f, c = cos(a), n = sin(a); float3 p = corner.xyz * s; p = float3(p.x * c + p.z * n, p.y, p.z * c - p.x * n);
    OnSprout o; o.at = bend(f, g.root, p, high, w, give); o.position = f.to_picture * float4(o.at, 1.0f); o.high = high; o.kind = part / 64.0f; o.windy = length(w);
    o.normal = normalize(float3(-g.land.y, 1.0f, -g.land.z)); o.own_chance = fract(plant.z * 7.13f); o.clouded = cloudy(f, noise, g.q); return o;
}
/// 1 in the light: a plant has the tone of the ground it stands on, a little sooner or later each.
inline float sprout_tone(constant Frame &f, depth2d<float> shade, depth2d<float> own, OnSprout in) {
    return ramp(-1e-4f, 1e-4f, dot(in.normal, f.sun.xyz) - 0.1f + (in.own_chance - 0.5f) * 0.1f) * step(0.5f, shaded(f, shade, own, in.at, in.normal)) * step(in.clouded, 0.56f);
}
inline half4 sprout_color(constant Frame &f, texture2d<float> noise, depth2d<float> shade, depth2d<float> own, OnSprout in, half3 a, half3 b) {
    float t = sprout_tone(f, shade, own, in); return done(away(f, noise, lamps(f, noise, mix(b, a, half(t)), in.at, float3(0.0f, 1.0f, 0.0f)), in.at));
}

// Water.

/// Pond.swift says the same, and explains each name. Whoever has such water tells it first.
struct Pond { float4x4 to_mirror; float4 wind_clear; float4 glow; float4 ring[10]; };

/// The sky's color in a direction. a: how soft its edges are. disc: how large sun or moon is.
inline half3 sky_at(constant Frame &f, float3 v, float a, float disc) {
    float band = f.band_disc_pale_go.x, y = v.y + 0.012f * sin(v.x * 7.0f); half3 c = color(f.hour.sky), d = color(f.hour.disc);
    c = mix(c, color(f.hour.high), half(ramp(band * 1.76f + a, band * 1.76f - a, y))); c = mix(c, color(f.hour.mid), half(ramp(band + a, band - a, y))); c = mix(c, color(f.hour.low), half(ramp(band * 0.44f + a, band * 0.44f - a, y)));
    float s = acos(clamp(dot(v, f.sun.xyz), -1.0f, 1.0f)), e = fwidth(s) + 1e-5f, R = mix(0.055f, 0.068f, f.hour.dim_moon_heat.y) * disc;
    c = mix(c, mix(c, d, 0.16h), half(ramp(R * 1.7f + e, R * 1.7f - e, s))); return mix(c, d, half(ramp(R + e, R - e, s)));
}
/// From what was drawn for a screen back to light.
inline half3 undone(half3 c) { return mix(c / 12.92h, pow((c + 0.055h) / 1.055h, half3(2.4h)), step(half3(0.04045h), c)); }
/// 0 to 1 where one of these rings is, at a place on water that is so far off: for water that doesn't mirror.
inline float rings_at(constant float4 *ring, float2 p, float far) {
    float k = 0.0f;
    for (int i = 0; i < 10; i++) {
        float4 R = ring[i]; if (R.z > 2.6f || R.w < 0.01f) continue;
        float l = length(p - R.xy), quick = sqrt(R.w), wide = (0.02f + 0.018f * R.w) * (1.0f + far * 0.035f);
        k = max(k, max(step(abs(l - R.z * 0.62f * quick), wide * max(0.0f, 1.0f - R.z / 2.6f)), step(abs(l - R.z * 0.36f * quick), wide * 0.7f * max(0.0f, 1.0f - R.z / 1.7f))));
    }
    return k;
}

// Ground that remembers. where: what `Sheet.told` says: its middle, how wide it is, and how much has fallen into it since.

constexpr sampler from_above(filter::linear, mip_filter::linear, address::clamp_to_edge);
/// Which of its pictures, each half as large as the one before, a pixel needs. Not within a branch: it asks the neighbors.
inline float sheet_level(float4 where, float2 p) { float2 x = dfdx(p), y = dfdy(p); return clamp(0.5f * log2(max(max(dot(x, x), dot(y, y)), 1e-12f)) + log2(2048.0f / where.z), 0.0f, 5.0f); }
/// How deep it is pressed at a place, 0 to 1.
inline float pressed(texture2d<float> sheet, float4 where, float2 p, float l) {
    float2 q = (p - where.xy) / where.z + 0.5f, e = min(q, 1.0f - q); return min(e.x, e.y) < 0.004f ? 0.0f : max(0.0f, sheet.sample(from_above, q, level(l)).x - where.w);
}

// The sky, for a country that has one of its own: a piece of three corners with `sky_corner` (Shaders.metal), which hands over this.

struct InSky { float4 position [[position]]; float3 way; };
/// A few stars, when it is dark.
inline half3 stars_in(constant Frame &f, half3 c, float3 v) {
    float2 at = float2(atan2(v.x, v.z) * 46.0f, v.y * 60.0f), g = floor(at), u = at - g - 0.5f;
    return mix(c, color(f.hour.disc), half(step(0.965f, chance(g)) * ramp(0.13f, 0.1f, length(u + (float2(chance(g + 3.0f), chance(g + 5.0f)) - 0.5f) * 0.6f)) * step(f.band_disc_pale_go.x, v.y) * 0.8f * ramp(0.45f, 0.8f, f.hour.dim_moon_heat.x)));
}
/// Its bands, without sun, moon and stars. a: how soft their edges are.
inline half3 bands_at(constant Frame &f, float3 v, float a) {
    float band = f.band_disc_pale_go.x, y = v.y + 0.012f * sin(v.x * 7.0f);
    half3 c = mix(color(f.hour.sky), color(f.hour.high), half(ramp(band * 1.76f + a, band * 1.76f - a, y))); c = mix(c, color(f.hour.mid), half(ramp(band + a, band - a, y))); return mix(c, color(f.hour.low), half(ramp(band * 0.44f + a, band * 0.44f - a, y)));
}
