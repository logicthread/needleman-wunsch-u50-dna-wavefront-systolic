# RESULTS_200K — a 200,000 × 200,000 alignment on the card (build S1t)

Run on 2026-12-01 with the **803.4 GCUPS build (S1t)**: the same xclbin as the 181 kbp measurement
(`nw_tile_u50_hw.xclbin`, 49,419,288 bytes, md5 `30c0725b8999912b4f81b019325845a8`, the file written by the
`--reuse_impl` recovery on 2026-10-30; the gate log of the 181 kbp run, `results/linear_s1t_gate_35a63b96/`, was made after it was written).
Evidence: `results/linear_s1t_200k_gate_16c8ead6/` (`stdout.txt`, `metrics.txt`, `results.csv`, `gate-log.txt`, `run.json`, `laptop_golden.json`).

## Result

| Quantity | Value | Label |
|---|---|---|
| Problem | **m = n = 200,000** exactly, 4.0 × 10¹⁰ cells (no padding to whole bands) | exact |
| Kernel score | **89,875** | measured |
| In-job CPU reference (`nw_align_ref`, 139.3 s) | 89,875 | measured |
| Laptop C golden, same seeds (21.8 s) | 89,875 | independent check |
| Laptop Biopython `PairwiseAligner`, same seeds (49.3 s) | 89,875 | independent check |
| On-card walker: status / steps / fills | 0 / 218,374 / 1,563 | measured |
| Card path score (re-scored by the host) | 89,875 = optimum, path ends at (m, n) | measured |
| Kernel time, best of 3 (median 50.314 ms) | **50.297 ms** | measured |
| Throughput | **795.3 GCUPS** (median 795.0) | **kernel-only**, measured |
| Same kernel time, counting the 51 whole bands the array runs (202,368 rows) | 804.7 GCUPS | derived |
| Kernel + walk, then ops readback | 65.450 ms (walk ≈ 15.2 ms), 5.704 ms | measured |
| End-to-end, as defined by the host (kernel + walk + readback = 71.15 ms) | 562.2 GCUPS | end-to-end |
| Direction buffers | 249.8 MiB per tile of a 256 MiB channel (97.6 % full), 7.56 GiB in total | derived, matches host print |
| Peak host RSS | 92 MB (direction buffers device-only) | measured (gate) |
| Job wall time | 150.5 s of the 300 s cap | measured |

The same job first ran a **partial-band check** on the same xclbin: m = 7,000 (1.76 bands), n = 20,000: kernel score −12,897 = CPU = laptop golden
(C and Biopython); on-card walker 20,001 steps, 110 fills, path score −12,897; **card ops IDENTICAL to the host walker**.
Silicon had only run whole-band query lengths before this (7,936 and 182,528 rows); this is the first card run with a partial last band.

## Consistency checks that were not asked for but came out

* Fills: 51 bands × 31 tiles = 1,581, minus the 18 tiles of the last band that the path never enters (it ends at row 199,999, tile 12 of band 50) = **1,563**, as measured.
  The 181 kbp run (46 whole bands) gave exactly 46 × 31 = 1,426.
* Directions: 4,092,852 beats per tile ≤ 4,194,304 beats of a channel; the derived capacity limit (≈ 202 kbp for a square problem, `docs/ARCHITECTURE.md` §6.3) holds with 2.4 % to spare.
* 795.3 GCUPS on 200,000 rows against 803.4 on 182,528 rows: the array runs 51 whole bands for 200,000 rows, so counting the padded rows gives 804.7.

## How it was run

Host: `linear/host/nw_gate_host.cpp` with three new options (`--check-m`, `--perf-m` for an exact query length, `--devonly-perf` for device-only direction buffers
in the perf phase). Reason for `--devonly-perf`: 31 × 262 MB mirrored in host memory would exceed the gate's 8 GiB address-space cap.
Arguments: `--check-bands 2 --check-n 20000 --check-m 7000 --perf-m 200000 --perf-n 200000 --devonly-perf --reps 3`.
Seeds are the host defaults (12345 check, 12346 perf). Laptop golden: `linear/verify/gold_200k.py`, `gold_200k_gm.c`.

## Limits of this evidence

* One job, 3 timed repetitions: no run-to-run spread.
* Random sequences, not genomes.
* With `--devonly-perf` the 0xFF pre-fill of the direction buffers is skipped, so a missing direction write would show stale HBM contents instead of a marker value.
  It would still have to produce the right score **and** a path that re-scores to the optimum, which it did; the check phase (pre-filled) is unaffected.
* Host-side packing and upload are excluded from "end-to-end", as in the 181 kbp run.
* Power, tuned CPU/GPU baselines: still not measured.
