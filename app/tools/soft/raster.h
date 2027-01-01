// The graphics chip that isn't there: what Metal.swift asks of raster.cpp.
#pragma once
#include <stdbool.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

typedef struct { int w, h, levels; const float *level[14]; } SoftPicture;
typedef struct {
    int corner, pixel; // which shaders; pixel -1: only depth
    const void *corner_buffer[16], *pixel_buffer[16]; const SoftPicture *corner_picture[16], *pixel_picture[16]; bool constants[16];
    int w, h, samples; uint8_t *color; float *depth; bool write_depth, coverage, mixes, front_is_ccw; int cull; // 0 nothing, 1 fronts, 2 backs
    double view[4]; int cut[4]; // where in it the picture lies: x, y, breadth, height; and what of it may be drawn on
    bool strip; int first, count, instances; const void *indices; int index_size; // 0, 2 or 4
} SoftCall;

int soft_find(const char *name);
void soft_draw(const SoftCall *);
/// How often four neighbors didn't ask the same questions, which a graphics chip answers with anything. And in which shader last.
long long soft_strayed(void);
const char *soft_strayed_in(void);
/// Half floats of a buffer into floats.
void soft_from_half(const void *from, float *to, long long n);
#ifdef __cplusplus
}
#endif
