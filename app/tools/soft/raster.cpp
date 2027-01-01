// Draws triangles as a graphics chip does: four samples a pixel where D3D and Metal have them, a color for each pixel and triangle, corners mixed
// in perspective, an edge that belongs to one of two triangles only. Pixels are worked out four at a time, in fibers, so that each can ask what
// its neighbors have.
#include <algorithm>
#include <atomic>
#include <condition_variable>
#include <cstring>
#include <functional>
#include <mutex>
#include <thread>
#include <vector>
#define NOMINMAX
#include <windows.h>
#include "raster.h"

typedef unsigned int uint;
struct SoftBind { const void *buffer[16]; const SoftPicture *texture[16]; };
struct SoftPixel { float color[4]; float depth; };
struct SoftShader { const char *name; bool fragment, neighbors, own_depth; int size; void (*corner)(const SoftBind &, uint, uint, void *); void (*pixel)(const SoftBind &, const void *, bool, SoftPixel &); void (*between)(const void *, const void *, const void *, float, float, float, void *); };
bool soft_constants[16];
static std::vector<const SoftShader *> &shaders() { static std::vector<const SoftShader *> l; return l; }
extern "C" int soft_add(const SoftShader *s) { shaders().push_back(s); return int(shaders().size()); }
extern "C" int soft_find(const char *name) { auto &l = shaders(); for (size_t i = 0; i < l.size(); i++) if (!strcmp(l[i]->name, name)) return int(i); return -1; }
extern "C" void soft_from_half(const void *from, float *to, long long n) { const _Float16 *h = (const _Float16 *)from; for (long long i = 0; i < n; i++) to[i] = h[i]; }

// Hands.

namespace {
struct Hands {
    std::vector<std::thread> all; std::mutex m; std::condition_variable go, over; std::function<void(int)> job; std::atomic<int> next{0}; int many = 0, busy = 0; long turn = 0;
    Hands() { int n = std::max(1u, std::thread::hardware_concurrency()); for (int i = 0; i < n; i++) all.emplace_back([this] { long seen = 0; for (;;) { { std::unique_lock<std::mutex> l(m); go.wait(l, [&] { return turn != seen; }); seen = turn; } for (int k; (k = next++) < many;) job(k); std::unique_lock<std::mutex> l(m); if (!--busy) over.notify_one(); } }); for (auto &t : all) t.detach(); }
    void run(int n, std::function<void(int)> f) { if (n <= 0) return; std::unique_lock<std::mutex> l(m); job = std::move(f); many = n; next = 0; busy = int(all.size()); turn++; go.notify_all(); over.wait(l, [&] { return !busy; }); }
};
Hands &hands() { static Hands *h = new Hands; return *h; }

// Four pixels.

std::atomic<long long> strayed{0}; std::atomic<const char *> strayed_in{""};
struct Four { void *home = nullptr, *lane[4]; float kept[2][4][8]; int round[4]; bool over[4]; int now = 0; const SoftShader *shader; const SoftBind *bind; alignas(16) char in[4][512]; bool front; SoftPixel out[4]; };
thread_local Four *four = nullptr;
void hand_on(Four &q) { for (int i = 1; i <= 4; i++) { int k = (q.now + i) & 3; if (!q.over[k]) { if (k == q.now) return; q.now = k; SwitchToFiber(q.lane[k]); return; } } SwitchToFiber(q.home); }
void WINAPI lane(void *p) { Four &q = *four; int k = int(intptr_t(p)); for (;;) { q.shader->pixel(*q.bind, q.in[k], q.front, q.out[k]); q.over[k] = true; hand_on(q); } }
/// Waits until all that are still at it have said their part of this round.
const float (*gather(const float *in, int n))[8] {
    Four &q = *four; int k = q.now, r = ++q.round[k]; for (int i = 0; i < n; i++) q.kept[r & 1][k][i] = in[i];
    for (int guard = 0; guard < 8; guard++) { bool all = true; for (int i = 0; i < 4; i++) if (!q.over[i] && q.round[i] < r) all = false; if (all) break; hand_on(q); }
    for (int i = 0; i < 4; i++) if (q.round[i] < r) { strayed++; strayed_in = q.shader->name; break; }
    return q.kept[r & 1];
}
void work(Four &q) {
    if (!q.shader->neighbors) { for (int k = 0; k < 4; k++) q.shader->pixel(*q.bind, q.in[k], q.front, q.out[k]); return; }
    if (!q.home) { q.home = ConvertThreadToFiber(nullptr); for (int k = 0; k < 4; k++) q.lane[k] = CreateFiber(1 << 18, lane, (void *)intptr_t(k)); }
    for (int k = 0; k < 4; k++) { q.round[k] = 0; q.over[k] = false; } q.now = 0; SwitchToFiber(q.lane[0]);
}
} // namespace
extern "C" void soft_quad(const float *in, int n, float *dx, float *dy) { auto v = gather(in, n); for (int i = 0; i < n; i++) { float a = v[0][i], b = v[1][i], c = v[2][i]; dx[i] = b - a; dy[i] = c - a; } }
extern "C" bool soft_any(bool b) { float f = b; auto v = gather(&f, 1); return v[0][0] + v[1][0] + v[2][0] + v[3][0] > 0; }
extern "C" long long soft_strayed(void) { return strayed; }
extern "C" const char *soft_strayed_in(void) { return strayed_in; }

// Triangles.

namespace {
struct Tri { long long x[3], y[3]; double area; double z0, zx, zy; float w[3]; const char *v[3]; int lx, hx, ly, hy; bool front; };
constexpr int SIDE = 64, SUB = 256;
// Where the four samples lie in a pixel, in 1/256.
constexpr int AT[4][2] = {{96, 32}, {224, 96}, {32, 160}, {160, 224}};
}

extern "C" void soft_draw(const SoftCall *c) {
    const SoftShader *vs = shaders()[c->corner], *fs = c->pixel >= 0 ? shaders()[c->pixel] : nullptr; for (int i = 0; i < 16; i++) soft_constants[i] = c->constants[i];
    SoftBind vb, fb; memcpy(vb.buffer, c->corner_buffer, sizeof vb.buffer); memcpy(vb.texture, c->corner_picture, sizeof vb.texture); memcpy(fb.buffer, c->pixel_buffer, sizeof fb.buffer); memcpy(fb.texture, c->pixel_picture, sizeof fb.texture);
    auto index = [&](int i) -> uint { return c->index_size == 4 ? ((const uint32_t *)c->indices)[i] : c->index_size == 2 ? ((const uint16_t *)c->indices)[i] : uint(c->first + i); };
    uint most = 0; for (int i = 0; i < c->count; i++) most = std::max(most, index(i)); const int each = int(most) + 1, stride = (vs->size + 15) & ~15; const size_t all = size_t(each) * c->instances; if (!c->count || !all) return;
    static std::vector<char> room; if (room.size() < all * stride + 16) room.resize(all * stride + 16); char *V = (char *)((uintptr_t(room.data()) + 15) & ~uintptr_t(15));
    const int step = 512; hands().run(int((all + step - 1) / step), [&](int b) { for (size_t i = size_t(b) * step; i < std::min(all, size_t(b + 1) * step); i++) vs->corner(vb, uint(i % each), uint(i / each), V + i * stride); });

    const int W = c->w, H = c->h, S = c->samples, tx = (W + SIDE - 1) / SIDE, ty = (H + SIDE - 1) / SIDE; static std::vector<Tri> tris; static std::vector<std::vector<int>> bins; static std::vector<char *> cut; tris.clear(); bins.resize(std::max(bins.size(), size_t(tx * ty))); for (auto &b : bins) b.clear(); for (char *p : cut) _aligned_free(p); cut.clear();
    auto setup = [&](const char *const v[3]) {
        Tri t; double X[3], Y[3], Z[3]; for (int i = 0; i < 3; i++) { const float *p = (const float *)v[i]; double w = 1.0 / p[3]; X[i] = (p[0] * w * 0.5 + 0.5) * c->view[2] + c->view[0]; Y[i] = (0.5 - p[1] * w * 0.5) * c->view[3] + c->view[1]; Z[i] = p[2] * w; t.w[i] = float(w); t.v[i] = v[i]; if (!(std::abs(X[i]) < 1e6 && std::abs(Y[i]) < 1e6)) return; t.x[i] = llround(X[i] * SUB); t.y[i] = llround(Y[i] * SUB); }
        long long a = (t.x[1] - t.x[0]) * (t.y[2] - t.y[0]) - (t.x[2] - t.x[0]) * (t.y[1] - t.y[0]); if (!a) return; bool ccw = a < 0; t.front = ccw == c->front_is_ccw; if ((c->cull == 2 && !t.front) || (c->cull == 1 && t.front)) return;
        if (a < 0) { std::swap(t.x[1], t.x[2]); std::swap(t.y[1], t.y[2]); std::swap(Z[1], Z[2]); std::swap(t.w[1], t.w[2]); std::swap(t.v[1], t.v[2]); a = -a; } t.area = double(a);
        double ax = double(t.x[1] - t.x[0]) / SUB, ay = double(t.y[1] - t.y[0]) / SUB, bx = double(t.x[2] - t.x[0]) / SUB, by = double(t.y[2] - t.y[0]) / SUB, d = ax * by - bx * ay, za = Z[1] - Z[0], zb = Z[2] - Z[0]; t.zx = (za * by - zb * ay) / d; t.zy = (zb * ax - za * bx) / d; t.z0 = Z[0] - t.zx * (double(t.x[0]) / SUB) - t.zy * (double(t.y[0]) / SUB);
        auto lo = [](long long a, long long b, long long c) { return std::min(a, std::min(b, c)); }; auto hi = [](long long a, long long b, long long c) { return std::max(a, std::max(b, c)); };
        t.lx = int(std::max((long long)c->cut[0], lo(t.x[0], t.x[1], t.x[2]) >> 8)); t.hx = int(std::min((long long)c->cut[0] + c->cut[2] - 1, hi(t.x[0], t.x[1], t.x[2]) >> 8)); t.ly = int(std::max((long long)c->cut[1], lo(t.y[0], t.y[1], t.y[2]) >> 8)); t.hy = int(std::min((long long)c->cut[1] + c->cut[3] - 1, hi(t.y[0], t.y[1], t.y[2]) >> 8)); if (t.lx > t.hx || t.ly > t.hy) return;
        int n = int(tris.size()); tris.push_back(t); for (int j = t.ly / SIDE; j <= t.hy / SIDE; j++) for (int i = t.lx / SIDE; i <= t.hx / SIDE; i++) bins[j * tx + i].push_back(n);
    };
    const int N = c->strip ? c->count - 2 : c->count / 3;
    for (int k = 0; k < c->instances; k++) for (int i = 0; i < N; i++) {
        const char *v[3]; for (int j = 0; j < 3; j++) { int o = c->strip ? i + (i & 1 ? (j == 0 ? 1 : j == 1 ? 0 : 2) : j) : i * 3 + j; v[j] = V + (size_t(k) * each + index(o)) * stride; }
        // What reaches behind the lens is cut there, and what reaches far beyond the picture's sides is cut, too: each is how far a corner is within.
        auto within = [](const float *p, int side) { return side == 0 ? p[2] : 100 * p[3] + (side == 1 ? p[0] : side == 2 ? -p[0] : side == 3 ? p[1] : -p[1]); };
        bool all_in = true; for (int j = 0; j < 3; j++) for (int side = 0; side < 5; side++) if (!(within((const float *)v[j], side) >= 0)) all_in = false; if (all_in && ((const float *)v[0])[3] > 1e-6f) { setup(v); continue; }
        std::vector<const char *> poly(v, v + 3);
        for (int side = 0; side < 5 && poly.size() > 2; side++) {
            std::vector<const char *> left; for (size_t j = 0; j < poly.size(); j++) { const char *a = poly[j], *b = poly[(j + 1) % poly.size()]; const float *p = (const float *)a, *q = (const float *)b; float da = within(p, side), db = within(q, side); if (da >= 0) left.push_back(a); if ((da >= 0) != (db >= 0)) { float s = da / (da - db); char *o = (char *)_aligned_malloc(stride, 16); cut.push_back(o); memcpy(o, v[0], vs->size); if (fs && fs->between) fs->between(a, b, b, 1 - s, s, 0, o); float *r = (float *)o; for (int e = 0; e < 4; e++) r[e] = p[e] + (q[e] - p[e]) * s; r[2] = std::max(r[2], 0.0f); left.push_back(o); } }
            poly.swap(left);
        }
        for (size_t j = 2; j < poly.size(); j++) { const char *t[3] = {poly[0], poly[j - 1], poly[j]}; setup(t); }
    }

    hands().run(tx * ty, [&](int b) {
        auto &bin = bins[b]; if (bin.empty()) return; if (!four) { four = (Four *)_aligned_malloc(sizeof(Four), 64); new (four) Four; } Four &q = *four; q.shader = fs; q.bind = &fb; const int bx = (b % tx) * SIDE, by = (b / tx) * SIDE;
        for (int n : bin) {
            const Tri &t = tris[n]; q.front = t.front; long long A[3], B[3], C[3]; for (int e = 0; e < 3; e++) { int i = (e + 1) % 3, j = (e + 2) % 3; A[e] = -(t.y[j] - t.y[i]); B[e] = t.x[j] - t.x[i]; C[e] = -(A[e] * t.x[i] + B[e] * t.y[i]); bool top = A[e] > 0 || (A[e] == 0 && B[e] > 0); if (!top) C[e] -= 1; }
            const int x0 = std::max(bx, t.lx) & ~1, x1 = std::min(bx + SIDE - 1, t.hx), y0 = std::max(by, t.ly) & ~1, y1 = std::min(by + SIDE - 1, t.hy);
            for (int y = y0; y <= y1; y += 2) for (int x = x0; x <= x1; x += 2) {
                int mask[4] = {0, 0, 0, 0}, any = 0; float z[4][4];
                for (int k = 0; k < 4; k++) { int px = x + (k & 1), py = y + (k >> 1); if (px >= W || py >= H) continue;
                    for (int s = 0; s < S; s++) { long long sx = (long long)px * SUB + (S == 1 ? 128 : AT[s][0]), sy = (long long)py * SUB + (S == 1 ? 128 : AT[s][1]); if (A[0] * sx + B[0] * sy + C[0] < 0 || A[1] * sx + B[1] * sy + C[1] < 0 || A[2] * sx + B[2] * sy + C[2] < 0) continue;
                        float d = float(std::min(1.0, std::max(0.0, t.z0 + t.zx * (double(sx) / SUB) + t.zy * (double(sy) / SUB)))); z[k][s] = d; if (!(fs && fs->own_depth) && !(d <= c->depth[(size_t(py) * W + px) * S + s])) continue; mask[k] |= 1 << s; }
                    any |= mask[k]; }
                if (!any) continue;
                if (!fs) { for (int k = 0; k < 4; k++) if (mask[k] && c->write_depth) c->depth[size_t(y + (k >> 1)) * W + x + (k & 1)] = z[k][0]; continue; }
                for (int k = 0; k < 4; k++) { double sx = (x + (k & 1) + 0.5) * SUB, sy = (y + (k >> 1) + 0.5) * SUB, e[3], sum = 0; for (int i = 0; i < 3; i++) { int m = (i + 1) % 3; e[i] = (double(A[i]) * (sx - t.x[m]) + double(B[i]) * (sy - t.y[m])) / t.area * t.w[i]; sum += e[i]; } memcpy(q.in[k], t.v[0], fs->size); fs->between(t.v[0], t.v[1], t.v[2], float(e[0] / sum), float(e[1] / sum), float(e[2] / sum), q.in[k]); }
                work(q);
                for (int k = 0; k < 4; k++) { if (!mask[k]) continue; const SoftPixel &o = q.out[k]; int m = mask[k], py = y + (k >> 1), px = x + (k & 1); if (c->coverage) { static const int cover[5] = {0, 1, 9, 11, 15}; m &= cover[std::min(4, std::max(0, int(o.color[3] * 4 + 0.5f)))]; }
                    uint8_t bgra[4]; for (int i = 0; i < 4; i++) { float v = o.color[i == 0 ? 2 : i == 2 ? 0 : i]; bgra[i] = uint8_t((v > 0 ? v < 1 ? v : 1 : 0) * 255 + 0.5f); } float alpha = std::min(1.0f, std::max(0.0f, o.color[3]));
                    for (int s = 0; s < S; s++) { if (!(m >> s & 1)) continue; size_t at = (size_t(py) * W + px) * S + s; if (fs->own_depth && !(o.depth <= c->depth[at])) continue; if (c->write_depth) c->depth[at] = fs->own_depth ? o.depth : z[k][s];
                        uint8_t *d = c->color + at * 4; if (c->mixes) { for (int i = 0; i < 3; i++) d[i] = uint8_t(d[i] + (bgra[i] - d[i]) * alpha + 0.5f); d[3] = uint8_t(bgra[3] + d[3] * (1 - alpha) + 0.5f); } else memcpy(d, bgra, 4); } }
            }
        }
    });
}
