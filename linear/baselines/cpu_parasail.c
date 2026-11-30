/* cpu_parasail.c -- CPU baseline for the S1t aligner: parasail (SIMD, striped, 32-bit scores),
 * global alignment, match +2, mismatch -1, linear gap -2 (open = extend = 2), SCORE ONLY.
 * No traceback: a CPU traceback of this size needs O(m*n) memory, so the CPU number is a scoring number.
 * Sequences come from the same xorshift32 generator as the card host (q first, then r).
 *
 *   cpu_parasail check               parasail score == repo golden (nw_ref.c) on 40 small pairs
 *   cpu_parasail pair M N SEED       one alignment, one thread: score and time
 *   cpu_parasail scale M N T ITERS   T threads, each an independent M x N pair; aggregate GCUPS
 *
 * Build: see run_cpu.sbatch (links libparasail.so from the pip wheel and ../src/nw_ref.c). */
#define _GNU_SOURCE
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <pthread.h>
#include <time.h>
#include "parasail.h"
#include "nw.h"

static double now_s(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + 1e-9 * t.tv_nsec; }
static uint32_t rs;
static uint32_t rnd(void) { rs ^= rs << 13; rs ^= rs >> 17; rs ^= rs << 5; return rs; }
static void gen(uint32_t seed, int64_t m, int64_t n, char *q, char *r, uint8_t *qb, uint8_t *rb) {
    static const char L[4] = {'A', 'C', 'G', 'T'};
    rs = seed ? seed : 1u;
    for (int64_t i = 0; i < m; ++i) { uint8_t v = rnd() & 3; q[i] = L[v]; if (qb) qb[i] = v; }
    for (int64_t j = 0; j < n; ++j) { uint8_t v = rnd() & 3; r[j] = L[v]; if (rb) rb[j] = v; }
    q[m] = r[n] = 0;
}
typedef parasail_result_t *(*pfn_t)(const char *, const int, const char *, const int, const int, const int, const parasail_matrix_t *);
static pfn_t g_fn = parasail_nw_scan_32;   /* chosen by `check`: the variant that matches the golden model */
static int score_with(pfn_t f, const char *q, int64_t m, const char *r, int64_t n, const parasail_matrix_t *mat) {
    parasail_result_t *res = f(q, (int)m, r, (int)n, 2, 2, mat);
    int s = res->score; parasail_result_free(res); return s;
}
static int score_of(const char *q, int64_t m, const char *r, int64_t n, const parasail_matrix_t *mat) {
    return score_with(g_fn, q, m, r, n, mat);
}
typedef struct { int64_t m, n; uint32_t seed; const parasail_matrix_t *mat; int score; double secs; } job_t;
static void *worker(void *p) {
    job_t *j = (job_t *)p;
    char *q = malloc(j->m + 1), *r = malloc(j->n + 1);
    gen(j->seed, j->m, j->n, q, r, NULL, NULL);
    double t = now_s(); j->score = score_of(q, j->m, r, j->n, j->mat); j->secs = now_s() - t;
    free(q); free(r); return NULL;
}
int main(int argc, char **argv) {
    parasail_matrix_t *mat = parasail_matrix_create("ACGT", 2, -1);
    if (argc >= 2 && !strcmp(argv[1], "check")) {
        int bad = 0;
        struct { const char *name; pfn_t f; int bad; } v[] = {
            {"nw_striped_32", parasail_nw_striped_32, 0}, {"nw_scan_32", parasail_nw_scan_32, 0},
            {"nw_diag_32", parasail_nw_diag_32, 0}, {"nw_striped_64", parasail_nw_striped_64, 0}, {"nw_scan_64", parasail_nw_scan_64, 0}};
        for (int k = 0; k < 40; ++k) {
            int64_t m = 1 + (k * 37) % 300, n = 1 + (k * 91) % 400;
            char *q = malloc(m + 1), *r = malloc(n + 1); uint8_t *qb = malloc(m), *rb = malloc(n);
            gen(7000 + k, m, n, q, r, qb, rb);
            int a = score_of(q, m, r, n, mat), b = nw_align_ref(qb, (int32_t)m, rb, (int32_t)n);
            for (unsigned t = 0; t < sizeof v / sizeof *v; ++t) if (score_with(v[t].f, q, m, r, n, mat) != b) ++v[t].bad;
            if (a != b) { printf("MISMATCH m=%ld n=%ld parasail %d golden %d\n", (long)m, (long)n, a, b); ++bad; }
            free(q); free(r); free(qb); free(rb);
        }
        for (unsigned t = 0; t < sizeof v / sizeof *v; ++t) printf("check variant %-14s %d of 40 pairs differ from golden\n", v[t].name, v[t].bad);
        printf("check (variant in use, nw_scan_32): %d of 40 pairs differ\n", bad); return bad != 0;
    }
    if (argc >= 5 && !strcmp(argv[1], "pair")) {
        job_t j = {atoll(argv[2]), atoll(argv[3]), (uint32_t)atoi(argv[4]), mat, 0, 0};
        worker(&j);
        printf("pair m=%ld n=%ld seed=%u score=%d time=%.3f s  %.3f GCUPS (1 thread, score only)\n",
               (long)j.m, (long)j.n, j.seed, j.score, j.secs, (double)j.m * j.n / j.secs / 1e9);
        return 0;
    }
    if (argc >= 6 && !strcmp(argv[1], "scale")) {
        int64_t m = atoll(argv[2]), n = atoll(argv[3]); int T = atoi(argv[4]), iters = atoi(argv[5]);
        for (int it = 0; it < iters; ++it) {
            pthread_t *th = malloc(T * sizeof *th); job_t *js = calloc(T, sizeof *js);
            for (int i = 0; i < T; ++i) { js[i].m = m; js[i].n = n; js[i].seed = 5000 + i; js[i].mat = mat; }
            double t = now_s();
            for (int i = 0; i < T; ++i) pthread_create(&th[i], NULL, worker, &js[i]);
            for (int i = 0; i < T; ++i) pthread_join(th[i], NULL);
            double wall = now_s() - t, slow = 0;
            for (int i = 0; i < T; ++i) if (js[i].secs > slow) slow = js[i].secs;
            printf("scale threads=%d iter=%d m=%ld n=%ld wall=%.3f s  aggregate %.3f GCUPS  (%.3f GCUPS per thread)\n",
                   T, it, (long)m, (long)n, wall, (double)T * m * n / wall / 1e9, (double)m * n / slow / 1e9);
            fflush(stdout); free(th); free(js);
        }
        return 0;
    }
    fprintf(stderr, "usage: %s check | pair M N SEED | scale M N THREADS ITERS\n", argv[0]); return 2;
}
