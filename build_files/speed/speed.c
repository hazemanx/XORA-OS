// XORA Speed Test's engine. The same five everyday jobs on every machine, so
// a Mac, an ARM board and a PC can be compared fairly. No libraries, no network,
// writes nothing. Built with clang -O2 everywhere.
//   speed [seconds per test]      one core, all cores, memory
//   speed long [minutes]          all cores until it's hot: how much speed is left?
#include <math.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec * 1e-9; }
static inline uint32_t rnd(uint32_t *s) { uint32_t x = *s; x ^= x << 13; x ^= x >> 17; x ^= x << 5; return *s = x; }

typedef struct { uint8_t *a, *b, *c; uint32_t *u, *h; float *f, *g; double *d; } Work;
enum { TEXT = 1 << 20, NUMS = 1 << 18, TAB = 1 << 19, W = 1024, H = 683, FFT = 4096 };

static Work *work_new(void) {
    Work *w = calloc(1, sizeof *w);
    w->a = malloc(TEXT + 64); w->b = malloc(TEXT * 2); w->c = malloc(TEXT + 64);
    w->u = malloc(NUMS * 4); w->h = malloc(TAB * 4);
    w->f = malloc(W * H * 3 * 4); w->g = malloc(W * H * 3 * 4); w->d = malloc(FFT * 4 * 8);
    // Text with the repeats real writing has.
    static const char *words[] = {"the ","music ","of ","water ","and ","computer ","a ","light ","quiet ","river ","to ","screen ","in ","window ","is ","stone ","file ","open ","song ","that "};
    uint32_t s = 2463534242u; size_t n = 0;
    while (n < TEXT) {
        const char *p = words[rnd(&s) % 20 * (rnd(&s) % 3 > 0)];
        while (*p && n < TEXT) w->a[n++] = *p++;
        if (rnd(&s) % 9 == 0 && n + 6 < TEXT) for (int i = 0; i < 5; i++) w->a[n++] = 'a' + rnd(&s) % 26;
    }
    for (int i = 0; i < W * H * 3; i++) w->f[i] = (rnd(&s) & 255) / 255.f;
    return w;
}
static void work_free(Work *w) { free(w->a); free(w->b); free(w->c); free(w->u); free(w->h); free(w->f); free(w->g); free(w->d); free(w); }

// 1. Packing files: squeeze a text and unpack it again.
static uint64_t t_pack(Work *w) {
    const uint8_t *in = w->a; uint8_t *o = w->b; static const int HB = 15;
    int32_t *head = (int32_t *)w->h; memset(head, 0xff, 4u << HB);
    size_t i = 0, n = 0;
    while (i + 4 < TEXT) {
        uint32_t v; memcpy(&v, in + i, 4);
        uint32_t k = v * 2654435761u >> (32 - HB); int32_t p = head[k]; head[k] = (int32_t)i;
        size_t len = 0;
        if (p >= 0 && i - (size_t)p < 65535) while (len < 255 && i + len < TEXT && in[p + len] == in[i + len]) len++;
        if (len >= 5) { o[n++] = 1; o[n++] = (uint8_t)len; size_t d = i - p; o[n++] = d & 255; o[n++] = d >> 8; i += len; }
        else { if (in[i] == 1) o[n++] = 1, o[n++] = 0; else o[n++] = in[i]; i++; }
    }
    while (i < TEXT) o[n++] = in[i++];
    uint8_t *c = w->c; size_t q = 0;
    for (size_t j = 0; j < n;) {
        if (o[j] == 1 && j + 1 < n && o[j + 1]) { size_t len = o[j + 1], d = o[j + 2] | o[j + 3] << 8; for (size_t x = 0; x < len; x++, q++) c[q] = c[q - d]; j += 4; }
        else if (o[j] == 1) { c[q++] = 1; j += 2; } else c[q++] = o[j++];
    }
    uint64_t sum = n; for (size_t j = 0; j < TEXT; j += 97) sum = sum * 31 + c[j];
    return q == TEXT && !memcmp(c, in, TEXT) ? sum : 0;
}

// 2. Sorting and searching: put a big list in order, then look things up.
static void sort_(uint32_t *a, int n) {
    while (n > 16) {
        uint32_t x = a[0], y = a[n / 2], z = a[n - 1], p = x < y ? (y < z ? y : x < z ? z : x) : (x < z ? x : y < z ? z : y);
        int i = 0, j = n - 1;
        for (;;) { while (a[i] < p) i++; while (a[j] > p) j--; if (i >= j) break; uint32_t t = a[i]; a[i++] = a[j]; a[j--] = t; }
        if (j + 1 < n - j - 1) { sort_(a, j + 1); a += j + 1; n -= j + 1; } else { sort_(a + j + 1, n - j - 1); n = j + 1; }
    }
    for (int i = 1; i < n; i++) { uint32_t v = a[i]; int j = i; for (; j && a[j - 1] > v; j--) a[j] = a[j - 1]; a[j] = v; }
}
static uint64_t t_sort(Work *w) {
    uint32_t s = 88172645u; for (int i = 0; i < NUMS; i++) w->u[i] = rnd(&s) | 1;
    memset(w->h, 0, TAB * 4);
    for (int i = 0; i < NUMS; i++) { uint32_t k = w->u[i] * 2654435761u >> 13; while (w->h[k]) k = (k + 1) & (TAB - 1); w->h[k] = w->u[i]; }
    sort_(w->u, NUMS);
    uint64_t sum = 0; s = 12345;
    for (int i = 0; i < NUMS; i++) {
        uint32_t v = w->u[rnd(&s) % NUMS], k = v * 2654435761u >> 13; while (w->h[k] != v) k = (k + 1) & (TAB - 1); sum += k;
        int lo = 0, hi = NUMS - 1; while (lo < hi) { int m = (lo + hi) / 2; if (w->u[m] < v) lo = m + 1; else hi = m; } sum = sum * 3 + lo;
    }
    return sum;
}

// 3. Music: filters and a spectrum, the work inside a music app.
static uint64_t t_music(Work *w) {
    double *re = w->d, *im = re + FFT, *tw = im + FFT; double sum = 0; uint32_t s = 7;
    for (int i = 0; i < FFT / 2; i++) { tw[2 * i] = cos(-2 * M_PI * i / FFT); tw[2 * i + 1] = sin(-2 * M_PI * i / FFT); }
    for (int block = 0; block < 24; block++) {
        for (int i = 0; i < FFT; i++) { re[i] = (rnd(&s) & 0xffff) / 65536.0 - 0.5; im[i] = 0; }
        for (int f = 0; f < 16; f++) {
            double c = cos(0.05 + f * 0.11), al = 0.2, a0 = 1 + al, b0 = (1 - c) / 2 / a0, b1 = 2 * b0, a1 = -2 * c / a0, a2 = (1 - al) / a0, z1 = 0, z2 = 0;
            for (int i = 0; i < FFT; i++) { double x = re[i], y = b0 * x + z1; z1 = b1 * x - a1 * y + z2; z2 = b0 * x - a2 * y; re[i] = x * 0.6 + y * 0.4; }
        }
        for (int i = 1, j = 0; i < FFT; i++) { int b = FFT >> 1; for (; j & b; b >>= 1) j ^= b; j ^= b; if (i < j) { double t = re[i]; re[i] = re[j]; re[j] = t; } }
        for (int len = 2; len <= FFT; len <<= 1) for (int i = 0; i < FFT; i += len) for (int k = 0, st = FFT / len; k < len / 2; k++) {
            double wr = tw[2 * k * st], wi = tw[2 * k * st + 1]; int p = i + k, q = p + len / 2;
            double xr = re[q] * wr - im[q] * wi, xi = re[q] * wi + im[q] * wr; re[q] = re[p] - xr; im[q] = im[p] - xi; re[p] += xr; im[p] += xi; }
        for (int i = 0; i < FFT; i += 5) sum += sqrt(re[i] * re[i] + im[i] * im[i]);
    }
    return (uint64_t)(sum * 16) | 1;
}

// 4. Photos: blur, sharpen and adjust the colours of a picture.
static uint64_t t_photo(Work *w) {
    const float *in = w->f; float *out = w->g; static const float k[5] = {0.06f, 0.24f, 0.40f, 0.24f, 0.06f};
    for (int y = 0; y < H; y++) for (int x = 6; x < W * 3 - 6; x++) {
        float v = 0; for (int i = -2; i <= 2; i++) v += in[y * W * 3 + x + i * 3] * k[i + 2];
        float d = in[y * W * 3 + x] * 1.5f - v * 0.5f; d = d < 0 ? 0 : d > 1 ? 1 : d;
        out[y * W * 3 + x] = d * d * (3 - 2 * d) * 0.9f + 0.05f;
    }
    float s = 0; for (int y = 2; y < H - 2; y++) for (int x = 0; x < W * 3; x += 1) {
        float v = 0; for (int i = -2; i <= 2; i++) v += out[(y + i) * W * 3 + (x < 6 ? 6 : x > W * 3 - 7 ? W * 3 - 7 : x)] * k[i + 2]; s += v * 0.001f; }
    return (uint64_t)(s * 16) | 1;
}

// 5. 3D: light bouncing around a small scene of balls.
typedef struct { float x, y, z; } V;
static inline V v(float x, float y, float z) { V r = {x, y, z}; return r; }
static inline V add(V a, V b, float s) { return v(a.x + b.x * s, a.y + b.y * s, a.z + b.z * s); }
static inline float dot(V a, V b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static uint64_t t_3d(Work *w) {
    (void)w; V c[24]; float r[24], sum = 0; uint32_t s = 99;
    for (int i = 0; i < 24; i++) { c[i] = v((rnd(&s) % 800) / 100.f - 4, (rnd(&s) % 500) / 100.f - 2.5f, 5 + (rnd(&s) % 600) / 100.f); r[i] = 0.4f + (rnd(&s) % 50) / 100.f; }
    for (int y = 0; y < 96; y++) for (int x = 0; x < 160; x++) {
        V o = v(0, 0, 0), d = v((x - 80) / 90.f, (y - 48) / 90.f, 1); d = add(v(0, 0, 0), d, 1 / sqrtf(dot(d, d))); float p = 1;
        for (int b = 0; b < 5; b++) {
            float best = 1e9f; int hit = -1;
            for (int i = 0; i < 24; i++) { V l = add(c[i], o, -1); float t = dot(l, d), q = dot(l, l) - t * t; if (t > 0 && q < r[i] * r[i]) { t -= sqrtf(r[i] * r[i] - q); if (t > 1e-3f && t < best) best = t, hit = i; } }
            if (hit < 0) { sum += p * (0.5f + 0.5f * d.y); break; }
            o = add(o, d, best); V n = add(o, c[hit], -1); n = add(v(0, 0, 0), n, 1 / r[hit]); d = add(d, n, -2 * dot(d, n)); p *= 0.8f;
        }
    }
    return (uint64_t)(sum * 4) | 1;
}

typedef struct { const char *id, *name; uint64_t (*run)(Work *); } Test;
static const Test T[] = {{"pack", "Packing files", t_pack}, {"sort", "Sorting and searching", t_sort}, {"music", "Music", t_music}, {"photo", "Photos", t_photo}, {"scene", "3D", t_3d}};
enum { NT = sizeof T / sizeof *T };

typedef struct { int test; double secs; double rate; uint64_t sum; int bad; volatile int *go; } Job;
static void *thread(void *p) {
    Job *j = p; Work *w = work_new(); uint64_t first = T[j->test].run(w); long n = 0;
    __atomic_add_fetch(j->go, 1, __ATOMIC_SEQ_CST); while (__atomic_load_n(j->go, __ATOMIC_SEQ_CST) < 1000000) usleep(200);
    double t0 = now(), t; do { j->bad |= T[j->test].run(w) != first || !first; n++; t = now() - t0; } while (t < j->secs);
    j->rate = n / t; j->sum = first; work_free(w); return 0;
}
static double run(int test, int threads, double secs, uint64_t *sum, int *bad) {
    pthread_t id[512]; Job j[512]; volatile int go = 0; double rate = 0;
    for (int i = 0; i < threads; i++) { j[i] = (Job){.test = test, .secs = secs, .go = &go}; pthread_create(&id[i], 0, thread, &j[i]); }
    while (__atomic_load_n(&go, __ATOMIC_SEQ_CST) < threads) usleep(200);
    __atomic_store_n(&go, 1000000, __ATOMIC_SEQ_CST);
    for (int i = 0; i < threads; i++) { pthread_join(id[i], 0); rate += j[i].rate; *bad |= j[i].bad; if (sum) *sum = j[i].sum; }
    return rate;
}

static void memory(double secs, double *gbs, double *ns) {
    size_t n = 64u << 20; uint64_t *a = malloc(n), *b = malloc(n); for (size_t i = 0; i < n / 8; i++) a[i] = i, b[i] = 0;
    double best = 0, end = now() + secs; do { double t = now(); memcpy(b, a, n); a[0] = b[n / 8 - 1]; double g = 2.0 * n / (now() - t) / 1e9; if (g > best) best = g; } while (now() < end);
    size_t m = n / 64; uint32_t s = 5; for (size_t i = 0; i < m; i++) a[i * 8] = i;
    for (size_t i = m - 1; i > 0; i--) { size_t k = ((uint64_t)rnd(&s) * i) >> 32; uint64_t t = a[i * 8]; a[i * 8] = a[k * 8]; a[k * 8] = t; }
    uint64_t p = 0; long c = 4000000; double t = now(); for (long i = 0; i < c; i++) p = a[p * 8];
    *ns = (now() - t) / c * 1e9 + (p == ~0ull); *gbs = best; free(a); free(b);
}

int main(int argc, char **argv) {
    int cores = (int)sysconf(_SC_NPROCESSORS_ONLN), bad = 0; if (cores > 512) cores = 512;
    setvbuf(stdout, 0, _IOLBF, 0);
    if (argc > 1 && !strcmp(argv[1], "long")) {
        double mins = argc > 2 ? atof(argv[2]) : 10, end = now() + mins * 60, first = 0, last = 0; int k = 0;
        printf("{\"cores\": %d, \"steps\": [", cores);
        while (now() < end) {   // each step is all five jobs, two seconds each
            double g = 0; for (int i = 0; i < NT; i++) g += log(run(i, cores, 2, 0, &bad)); g = exp(g / NT);
            if (k == 0) first = g; last = k < 2 ? g : last * 0.5 + g * 0.5; printf("%s%.2f", k++ ? ", " : "", g);
        }
        printf("], \"kept_percent\": %.0f, \"ok\": %s}\n", 100 * last / first, bad ? "false" : "true"); return bad;
    }
    double secs = argc > 1 ? atof(argv[1]) : 3; if (secs <= 0) secs = 3;
    printf("{\"cores\": %d, \"tests\": [\n", cores);
    for (int i = 0; i < NT; i++) {
        uint64_t sum = 0; double one = 0; for (int k = 0; k < 3; k++) { double r = run(i, 1, secs / 3, &sum, &bad); if (r > one) one = r; }
        double all = run(i, cores, secs, 0, &bad);
        printf("  {\"id\": \"%s\", \"name\": \"%s\", \"one\": %.3f, \"all\": %.3f, \"check\": \"%llx\"}%s\n", T[i].id, T[i].name, one, all, (unsigned long long)sum, i < NT - 1 ? "," : "");
    }
    double gbs, ns; memory(secs / 2, &gbs, &ns);
    printf("], \"memory_gb_s\": %.1f, \"memory_ns\": %.0f, \"ok\": %s}\n", gbs, ns, bad ? "false" : "true");
    return bad;
}
