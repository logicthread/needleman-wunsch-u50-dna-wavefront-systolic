/* nw.h — scoring constants and the CPU golden model for the S1t aligner.
 *
 * Needleman-Wunsch, GLOBAL alignment, LINEAR gap:  match +2, mismatch -1, gap -2.
 *
 * What this header is for. The accelerator (kernel_tile_1b_s1t.cpp) never includes it; the host,
 * the on-card-walker tests and the verification drivers do. It carries
 *   - the scoring constants every software model uses, and
 *   - nw_align_ref(): the row-major golden DP that everything else is checked against
 *     (defined in nw_ref.c).
 * The hardware's own recurrence and its lookup-table PE are in nw_wave.h / nw_wave_lut.h.
 *
 * A property worth knowing (used only as a cross-check, never by the hardware). With these three
 * numbers, for ANY global alignment of lengths m and n with a matches, b mismatches and g gap columns,
 * m + n = 2a + 2b + g and the score is 2a - b - 2g = (m + n) - 3(b + g). So maximising the score is
 * minimising unit-cost edit distance: score = (m + n) - 3 * editdist(q, r). The harness in
 * linear/verify checks this identity against the DP on generated cases. It holds only for global
 * alignment and only for this scoring triple (change the gap to -3 and it no longer holds).
 */
#ifndef NW_H_
#define NW_H_

#include <stdint.h>

/* 2-bit DNA plus one ambiguity code used by the software models. NW_N matches nothing,
 * not even another N. The hardware path is ACGT only. */
enum { NW_A = 0, NW_C = 1, NW_G = 2, NW_T = 3, NW_N = 4 };

#define NW_MATCH     ( 2)
#define NW_MISMATCH  (-1)
#define NW_GAP       (-2)

/* Row-major O(m*n) time, O(n) space Needleman-Wunsch in the score domain, linear gap.
 * Returns H[m][n]. Score only: a traceback needs the whole matrix, which the card
 * keeps in HBM as base-3 directions and walks itself (wv_tb_walk.h). */
int32_t nw_align_ref(const uint8_t *q, int32_t m,
                     const uint8_t *r, int32_t n);

#endif /* NW_H_ */
