// As much of Apple's metal_stdlib as our shaders use, for a C++ compiler (clang), so that the very same .metal files run without a Mac.
// It is strict where Metal is: half and float don't mix by themselves, and a float3 is made of exactly three numbers.
// `half` is a real one of 16 bits. What asks the neighbors (fwidth, dfdx, quad_any) stops until all four pixels are there: raster.cpp.
#pragma once
#include <stddef.h>
#include <stdint.h>

typedef _Float16 half;
typedef unsigned int uint;
typedef unsigned short ushort;
typedef unsigned char uchar;
#define SOFT_VEC(T) typedef T T##2 __attribute__((ext_vector_type(2))); typedef T T##3 __attribute__((ext_vector_type(3))); typedef T T##4 __attribute__((ext_vector_type(4)));
SOFT_VEC(float) SOFT_VEC(half) SOFT_VEC(int) SOFT_VEC(uint) SOFT_VEC(short) SOFT_VEC(ushort) SOFT_VEC(char) SOFT_VEC(uchar)
constexpr half operator""h(long double v) { return half(v); }

/// A picture in memory: always floats, four to a texel, or one if it is a depth.
struct SoftImage { int w, h, levels; const float *level[14]; };
extern "C" void soft_quad(const float *in, int n, float *dx, float *dy);
extern "C" bool soft_any(bool b);
extern bool soft_constants[16];

namespace metal {
template <class T, int N> using vec = T __attribute__((ext_vector_type(N)));
template <class T, int N> struct packed { T d[N]; operator vec<T, N>() const { vec<T, N> r; for (int i = 0; i < N; i++) r[i] = d[i]; return r; } };

// float3(.): of a number, of a vector of another kind, or of pieces.
template <class T, int N> struct Maker {
    vec<T, N> r; int n = 0;
    template <class U> void put(U u) { if (n < N) r[n] = T(u); n++; }
    template <class U, int M> void put(vec<U, M> u) { for (int i = 0; i < M; i++) { if (n < N) r[n] = T(u[i]); n++; } }
    template <class U, int M> void put(packed<U, M> u) { for (int i = 0; i < M; i++) { if (n < N) r[n] = T(u.d[i]); n++; } }
};
template <class U> struct Size { static constexpr int n = 1; };
template <class U, int M> struct Size<vec<U, M>> { static constexpr int n = M; };
template <class U, int M> struct Size<packed<U, M>> { static constexpr int n = M; };
template <class T, int N, class... A> inline vec<T, N> make(A... a) {
    constexpr int all = (Size<A>::n + ...); static_assert(all == N || (sizeof...(A) == 1 && all == 1), "as many numbers as it has places, or one");
    Maker<T, N> m; (m.put(a), ...); if (all == 1) for (int i = 1; i < N; i++) m.r[i] = m.r[0]; return m.r;
}

// Arithmetic. Each for float and half, alone and in vectors.
#define SOFT_ONE(name, expr) inline float name(float x) { return expr; } inline half name(half y) { float x = y; return half(expr); } \
    template <class T, int N> inline vec<T, N> name(vec<T, N> v) { for (int i = 0; i < N; i++) v[i] = name(v[i]); return v; }
SOFT_ONE(floor, __builtin_floorf(x)) SOFT_ONE(ceil, __builtin_ceilf(x)) SOFT_ONE(round, __builtin_roundf(x)) SOFT_ONE(abs, __builtin_fabsf(x)) SOFT_ONE(sqrt, __builtin_sqrtf(x)) SOFT_ONE(sin, __builtin_sinf(x)) SOFT_ONE(cos, __builtin_cosf(x))
SOFT_ONE(acos, __builtin_acosf(x)) SOFT_ONE(asin, __builtin_asinf(x)) SOFT_ONE(atan, __builtin_atanf(x)) SOFT_ONE(exp, __builtin_expf(x)) SOFT_ONE(log, __builtin_logf(x)) SOFT_ONE(log2, __builtin_log2f(x)) SOFT_ONE(fract, x - __builtin_floorf(x)) SOFT_ONE(saturate, x < 0.0f ? 0.0f : x > 1.0f ? 1.0f : x) SOFT_ONE(sign, float(x > 0) - float(x < 0))
#define SOFT_TWO(name, expr) inline float name(float x, float y) { return expr; } inline half name(half a, half b) { float x = a, y = b; return half(expr); } \
    template <class T, int N> inline vec<T, N> name(vec<T, N> a, vec<T, N> b) { for (int i = 0; i < N; i++) a[i] = name(a[i], b[i]); return a; }
SOFT_TWO(min, y < x ? y : x) SOFT_TWO(max, x < y ? y : x) SOFT_TWO(pow, __builtin_powf(x, y)) SOFT_TWO(atan2, __builtin_atan2f(x, y)) SOFT_TWO(step, y < x ? 0.0f : 1.0f) SOFT_TWO(fmod, __builtin_fmodf(x, y))
inline int min(int a, int b) { return a < b ? a : b; } inline int max(int a, int b) { return a < b ? b : a; } inline uint min(uint a, uint b) { return a < b ? a : b; } inline uint max(uint a, uint b) { return a < b ? b : a; } inline int abs(int a) { return a < 0 ? -a : a; }
template <class T, int N> inline vec<T, N> min(vec<T, N> a, T b) { return min(a, make<T, N>(b)); }
template <class T, int N> inline vec<T, N> max(vec<T, N> a, T b) { return max(a, make<T, N>(b)); }
template <class T, int N> inline vec<T, N> step(T a, vec<T, N> b) { return step(make<T, N>(a), b); }
inline float clamp(float x, float a, float b) { return min(max(x, a), b); } inline half clamp(half x, half a, half b) { return min(max(x, a), b); } inline int clamp(int x, int a, int b) { return min(max(x, a), b); }
template <class T, int N> inline vec<T, N> clamp(vec<T, N> x, T a, T b) { return min(max(x, a), b); }
template <class T, int N> inline vec<T, N> clamp(vec<T, N> x, vec<T, N> a, vec<T, N> b) { return min(max(x, a), b); }
inline float mix(float a, float b, float k) { return a + (b - a) * k; } inline half mix(half a, half b, half k) { return a + (b - a) * k; }
template <class T, int N> inline vec<T, N> mix(vec<T, N> a, vec<T, N> b, T k) { return a + (b - a) * k; }
template <class T, int N> inline vec<T, N> mix(vec<T, N> a, vec<T, N> b, vec<T, N> k) { return a + (b - a) * k; }
template <class T, int N> inline T dot(vec<T, N> a, vec<T, N> b) { T s = 0; for (int i = 0; i < N; i++) s += a[i] * b[i]; return s; }
template <class T, int N> inline T length(vec<T, N> a) { return sqrt(dot(a, a)); }
template <class T, int N> inline T distance(vec<T, N> a, vec<T, N> b) { return length(a - b); }
template <class T, int N> inline vec<T, N> normalize(vec<T, N> a) { return a * (T(1) / length(a)); }
template <class T> inline vec<T, 3> cross(vec<T, 3> a, vec<T, 3> b) { return a.yzx * b.zxy - a.zxy * b.yzx; }
template <class T, int N> inline vec<T, N> reflect(vec<T, N> i, vec<T, N> n) { return i - T(2) * dot(n, i) * n; }
template <class T, int N> inline vec<T, N> select(vec<T, N> a, vec<T, N> b, bool c) { return c ? b : a; }
inline float select(float a, float b, bool c) { return c ? b : a; } inline half select(half a, half b, bool c) { return c ? b : a; }

// The neighbors.
inline float dfdx(float v) { float x, y; soft_quad(&v, 1, &x, &y); return x; }
inline float dfdy(float v) { float x, y; soft_quad(&v, 1, &x, &y); return y; }
inline float fwidth(float v) { float x, y; soft_quad(&v, 1, &x, &y); return __builtin_fabsf(x) + __builtin_fabsf(y); }
inline half dfdx(half v) { return half(dfdx(float(v))); } inline half dfdy(half v) { return half(dfdy(float(v))); } inline half fwidth(half v) { return half(fwidth(float(v))); }
template <int N> inline vec<float, N> dfdx(vec<float, N> v) { float i[N], x[N], y[N]; for (int k = 0; k < N; k++) i[k] = v[k]; soft_quad(i, N, x, y); for (int k = 0; k < N; k++) v[k] = x[k]; return v; }
template <int N> inline vec<float, N> dfdy(vec<float, N> v) { float i[N], x[N], y[N]; for (int k = 0; k < N; k++) i[k] = v[k]; soft_quad(i, N, x, y); for (int k = 0; k < N; k++) v[k] = y[k]; return v; }
template <int N> inline vec<float, N> fwidth(vec<float, N> v) { return abs(dfdx(v)) + abs(dfdy(v)); }
inline bool quad_any(bool b) { return soft_any(b); }

struct float4x4 { float4 columns[4]; };
inline float4 operator*(const float4x4 &m, float4 v) { return m.columns[0] * v.x + m.columns[1] * v.y + m.columns[2] * v.z + m.columns[3] * v.w; }

// Pictures.
enum class filter { nearest, linear }; enum class mip_filter { none, nearest, linear }; enum class address { clamp_to_edge, repeat, mirrored_repeat, clamp_to_zero }; enum class compare_func { never, less, less_equal, greater, greater_equal, equal, not_equal, always }; enum class coord { normalized, pixel };
struct max_anisotropy { int n; constexpr explicit max_anisotropy(int n) : n(n) {} };
struct level { float v; explicit level(float v) : v(v) {} };
struct sampler {
    filter f = filter::nearest; mip_filter m = mip_filter::none; address a = address::clamp_to_edge; compare_func c = compare_func::never; coord k = coord::normalized;
    constexpr void set(filter x) { f = x; } constexpr void set(mip_filter x) { m = x; } constexpr void set(address x) { a = x; } constexpr void set(compare_func x) { c = x; } constexpr void set(max_anisotropy) {} constexpr void set(coord x) { k = x; }
    template <class... O> constexpr sampler(O... o) { (set(o), ...); }
};
inline int soft_wrap(int i, int n, address a) { return a == address::repeat ? ((i % n) + n) % n : i < 0 ? 0 : i >= n ? n - 1 : i; }
template <class T> struct texture2d {
    const SoftImage *image;
    vec<T, 4> texel(int x, int y, int l) const { int w = max(1, image->w >> l); const float *p = image->level[l] + (size_t(y) * w + x) * 4; vec<T, 4> r; for (int i = 0; i < 4; i++) r[i] = T(p[i]); return r; }
    vec<T, 4> at(const sampler &s, float2 uv, int l) const {
        int w = max(1, image->w >> l), h = max(1, image->h >> l); float x = s.k == coord::pixel ? uv.x : uv.x * w, y = s.k == coord::pixel ? uv.y : uv.y * h;
        if (s.f == filter::nearest) return texel(soft_wrap(int(__builtin_floorf(x)), w, s.a), soft_wrap(int(__builtin_floorf(y)), h, s.a), l);
        x -= 0.5f; y -= 0.5f; int i = int(__builtin_floorf(x)), j = int(__builtin_floorf(y)); T u = T(__builtin_floorf((x - i) * 256 + 0.5f) / 256), v = T(__builtin_floorf((y - j) * 256 + 0.5f) / 256); /* graphics chips mix in steps of a 256th */ int i0 = soft_wrap(i, w, s.a), i1 = soft_wrap(i + 1, w, s.a), j0 = soft_wrap(j, h, s.a), j1 = soft_wrap(j + 1, h, s.a);
        return mix(mix(texel(i0, j0, l), texel(i1, j0, l), u), mix(texel(i0, j1, l), texel(i1, j1, l), u), v);
    }
    vec<T, 4> sample(const sampler &s, float2 uv, level l) const { if (s.m == mip_filter::none) return at(s, uv, 0); float q = clamp(l.v, 0.0f, float(image->levels - 1)); int i = int(q); return i + 1 < image->levels ? mix(at(s, uv, i), at(s, uv, i + 1), T(q - i)) : at(s, uv, i); }
    vec<T, 4> sample(const sampler &s, float2 uv) const {
        if (s.m == mip_filter::none || image->levels < 2) return at(s, uv, 0);
        float in[2] = {uv.x * image->w, uv.y * image->h}, x[2], y[2]; soft_quad(in, 2, x, y); float a = x[0] * x[0] + x[1] * x[1], b = y[0] * y[0] + y[1] * y[1], lo = min(a, b), hi = max(a, b); // four samples at most along the longer way
        return sample(s, uv, level(0.5f * __builtin_log2f(max(max(lo, hi / 16.0f), 1e-8f))));
    }
    vec<T, 4> read(uint2 p, uint l = 0) const { return texel(int(p.x), int(p.y), int(l)); }
    uint get_width(uint l = 0) const { return max(1, image->w >> l); } uint get_height(uint l = 0) const { return max(1, image->h >> l); }
};
template <class T> struct depth2d {
    const SoftImage *image;
    float sample_compare(const sampler &s, float2 uv, float z, level = level(0.0f)) const {
        int w = image->w, h = image->h; const float *p = image->level[0]; float x = uv.x * w - 0.5f, y = uv.y * h - 0.5f; int i = int(__builtin_floorf(x)), j = int(__builtin_floorf(y)); float u = x - i, v = y - j;
        auto lit = [&](int a, int b) { return z <= p[size_t(soft_wrap(b, h, s.a)) * w + soft_wrap(a, w, s.a)] ? 1.0f : 0.0f; };
        return mix(mix(lit(i, j), lit(i + 1, j), u), mix(lit(i, j + 1), lit(i + 1, j + 1), u), v);
    }
    float sample(const sampler &s, float2 uv) const { int w = image->w, h = image->h; return image->level[0][size_t(soft_wrap(int(uv.y * h), h, s.a)) * w + soft_wrap(int(uv.x * w), w, s.a)]; }
};
} // namespace metal
typedef metal::packed<float, 2> packed_float2; typedef metal::packed<float, 3> packed_float3; typedef metal::packed<half, 3> packed_half3; typedef metal::packed<char, 3> packed_char3; typedef metal::packed<half, 4> packed_half4;
using metal::float4x4;

/// What a call can ask for, and how the rasterizer finds a shader: generated by soft.mjs out of each function's own signature.
struct SoftBind { const void *buffer[16]; const SoftImage *texture[16]; };
struct SoftPixel { float color[4]; float depth; };
struct SoftShader {
    const char *name; bool fragment, neighbors, own_depth; int size;
    void (*corner)(const SoftBind &, uint id, uint instance, void *out);
    void (*pixel)(const SoftBind &, const void *in, bool front, SoftPixel &out);
    void (*between)(const void *a, const void *b, const void *c, float x, float y, float z, void *out);
};
extern "C" int soft_add(const SoftShader *);

// From here on the words of Metal.
#define float2(...) metal::make<float, 2>(__VA_ARGS__)
#define float3(...) metal::make<float, 3>(__VA_ARGS__)
#define float4(...) metal::make<float, 4>(__VA_ARGS__)
#define half2(...) metal::make<half, 2>(__VA_ARGS__)
#define half3(...) metal::make<half, 3>(__VA_ARGS__)
#define half4(...) metal::make<half, 4>(__VA_ARGS__)
#define int2(...) metal::make<int, 2>(__VA_ARGS__)
#define int3(...) metal::make<int, 3>(__VA_ARGS__)
#define uint2(...) metal::make<uint, 2>(__VA_ARGS__)
#define uint3(...) metal::make<uint, 3>(__VA_ARGS__)
#define char3(...) metal::make<char, 3>(__VA_ARGS__)
#define constant const
#define device
#define thread
#define vertex static
#define fragment static
