#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
/* Draws triangles straight from above. v: x,y in pixels, z in yards, u,v, r,g,b per corner. */
typedef struct { int w, h, levels; const uint8_t *data[14]; } Tex;
static void texel(const Tex *t, int l, float u, float v, float *out) {
    int w = t->w >> l, h = t->h >> l; if (w < 1) w = 1; if (h < 1) h = 1;
    u = (u - floorf(u)) * w - .5f; v = (v - floorf(v)) * h - .5f;
    int x = (int)floorf(u), y = (int)floorf(v); float fx = u - x, fy = v - y;
    for (int c = 0; c < 4; c++) out[c] = 0;
    for (int j = 0; j < 2; j++) for (int i = 0; i < 2; i++) {
        const uint8_t *p = t->data[l] + 4 * ((((y + j) % h + h) % h) * w + ((x + i) % w + w) % w);
        float k = (i ? fx : 1 - fx) * (j ? fy : 1 - fy);
        for (int c = 0; c < 4; c++) out[c] += p[c] * k;
    }
}
void draw(int n, const float *v, const int32_t *mat, const Tex *tex, int W, int H, float cap, float *rgb, float *zb, float *nrm, uint8_t *kind, float *over, uint8_t *in) {
    for (int i = 0; i < n; i++, v += 24) {
        const float *a = v, *b = v + 8, *c = v + 16;
        float minx = fminf(a[0], fminf(b[0], c[0])), maxx = fmaxf(a[0], fmaxf(b[0], c[0])), miny = fminf(a[1], fminf(b[1], c[1])), maxy = fmaxf(a[1], fmaxf(b[1], c[1]));
        if (maxx < 0 || maxy < 0 || minx >= W || miny >= H) continue;
        float area = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1]);
        if (fabsf(area) < 1e-6f) continue;
        int m = mat[i * 2], blend = mat[i * 2 + 1] & 255, k = mat[i * 2 + 1] >> 8; const Tex *t = m < 0 ? 0 : tex + m; int lod = 0;
        if (t) {
            float ua = fabsf((b[3] - a[3]) * (c[4] - a[4]) - (c[3] - a[3]) * (b[4] - a[4])) * t->w * t->h / fabsf(area);
            lod = (int)floorf(.5f * log2f(fmaxf(ua, 1e-9f)) + .5f); if (lod < 0) lod = 0; if (lod >= t->levels) lod = t->levels - 1;
        }
        float gx = ((b[2] - a[2]) * (c[1] - a[1]) - (c[2] - a[2]) * (b[1] - a[1])) / area, gy = ((c[2] - a[2]) * (b[0] - a[0]) - (b[2] - a[2]) * (c[0] - a[0])) / area;
        int x0 = (int)fmaxf(0, ceilf(minx - .5f)), x1 = (int)fminf(W - 1, floorf(maxx - .5f)), y0 = (int)fmaxf(0, ceilf(miny - .5f)), y1 = (int)fminf(H - 1, floorf(maxy - .5f));
        for (int y = y0; y <= y1; y++) for (int x = x0; x <= x1; x++) {
            float px = x + .5f, py = y + .5f;
            float wb = ((px - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (py - a[1])) / area, wc = ((b[0] - a[0]) * (py - a[1]) - (px - a[0]) * (b[1] - a[1])) / area, wa = 1 - wb - wc;
            if (wa < -1e-5f || wb < -1e-5f || wc < -1e-5f) continue;
            float z = wa * a[2] + wb * b[2] + wc * c[2]; int at = y * W + x;
            if (z > cap) { if (k == 2 && z < cap + 18 && z < over[at]) { over[at] = z; in[at] = area < 0; } continue; }
            if (z <= zb[at]) continue;
            float s[4] = {150, 150, 150, 255};
            if (t) texel(t, lod, wa * a[3] + wb * b[3] + wc * c[3], wa * a[4] + wb * b[4] + wc * c[4], s);
            if (blend && s[3] < 110) continue;
            zb[at] = z; nrm[at * 2] = gx; nrm[at * 2 + 1] = gy; kind[at] = k | (area > 0 ? 8 : 0);
            for (int q = 0; q < 3; q++) rgb[at * 3 + q] = s[q] * (wa * a[5 + q] + wb * b[5 + q] + wc * c[5 + q]);
        }
    }
}
/* Marks the boxes a triangle goes through: one bit per layer above `low`. v: x,y in cells, z in layers. */
void fill(int n, const float *v, int W, int H, int L, uint64_t *out) {
    for (int i = 0; i < n; i++, v += 9) {
        const float *a = v, *b = v + 3, *c = v + 6; float far = 0;
        if (fminf(a[2], fminf(b[2], c[2])) > L || fmaxf(a[2], fmaxf(b[2], c[2])) < 0) continue;
        if (fmaxf(a[0], fmaxf(b[0], c[0])) < 0 || fminf(a[0], fminf(b[0], c[0])) > W || fmaxf(a[1], fmaxf(b[1], c[1])) < 0 || fminf(a[1], fminf(b[1], c[1])) > H) continue;
        for (int q = 0; q < 3; q++) far = fmaxf(far, fmaxf(fabsf(a[q] - b[q]), fmaxf(fabsf(a[q] - c[q]), fabsf(b[q] - c[q]))));
        int s = (int)ceilf(far * 2.5f) + 1;
        for (int j = 0; j <= s; j++) for (int k = 0; k <= s - j; k++) {
            float p = (float)j / s, r = (float)k / s, o = 1 - p - r;
            int x = (int)floorf(o * a[0] + p * b[0] + r * c[0]), y = (int)floorf(o * a[1] + p * b[1] + r * c[1]), z = (int)floorf(o * a[2] + p * b[2] + r * c[2]);
            if (x >= 0 && y >= 0 && z >= 0 && x < W && y < H && z < L) out[y * W + x] |= 1ull << z;
        }
    }
}
/* Heights at which a cell's middle is covered, up to K each. v: x,y in cells, z in yards; steep faces are left out. */
void heights(int n, const float *v, int W, int H, int K, float *out, int32_t *count) {
    for (int i = 0; i < n; i++, v += 9) {
        const float *a = v, *b = v + 3, *c = v + 6;
        float area = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1]);
        if (fabsf(area) < 1e-6f) continue;
        float gx = ((b[2] - a[2]) * (c[1] - a[1]) - (c[2] - a[2]) * (b[1] - a[1])) / area, gy = ((c[2] - a[2]) * (b[0] - a[0]) - (b[2] - a[2]) * (c[0] - a[0])) / area;
        if (gx * gx + gy * gy > 2.25f) continue;
        int x0 = (int)fmaxf(0, ceilf(fminf(a[0], fminf(b[0], c[0])) - .5f)), x1 = (int)fminf(W - 1, floorf(fmaxf(a[0], fmaxf(b[0], c[0])) - .5f)), y0 = (int)fmaxf(0, ceilf(fminf(a[1], fminf(b[1], c[1])) - .5f)), y1 = (int)fminf(H - 1, floorf(fmaxf(a[1], fmaxf(b[1], c[1])) - .5f));
        for (int y = y0; y <= y1; y++) for (int x = x0; x <= x1; x++) {
            float px = x + .5f, py = y + .5f, wb = ((px - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (py - a[1])) / area, wc = ((b[0] - a[0]) * (py - a[1]) - (px - a[0]) * (b[1] - a[1])) / area;
            if (wb < 0 || wc < 0 || wb + wc > 1) continue;
            int at = y * W + x; if (count[at] < K) out[at * K + count[at]++] = a[2] + wb * (b[2] - a[2]) + wc * (c[2] - a[2]);
        }
    }
}
