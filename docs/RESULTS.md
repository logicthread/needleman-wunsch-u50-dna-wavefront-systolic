# RESULTS — every measured number of build S1t, on one page

Build S1t: 3,968 PE, 205.3 MHz, on-card traceback; one bitstream (`nw_tile_u50_hw.xclbin`, md5 `30c0725b8999912b4f81b019325845a8`) for every run
below. Hardware: Alveo U50 behind the course gate. Labels: **kernel-only** = the scoring kernel with the walk switched off, best of N launches;
**end-to-end** = as defined by the host program (kernel + on-card walk + readback; excludes host packing, buffer allocation and input upload);
**derived** = arithmetic on measured numbers. The raw output of every run is in `results/`; `python3 scripts/summarize_results.py` prints
the table and the statistics below from those files.

## 1. Card runs

| Folder in `results/` | Problem (m × n) | Kernel time, best | GCUPS kernel-only, best / median | Score = CPU reference | Path re-scores to the optimum |
|---|---|---|---|---|---|
| `linear_s1t_gate_35a63b96` | 182,528 × 181,019 | 41.127 ms | 803.39 / 803.04 (3 reps) | yes (81,778) | yes |
| `linear_s1t_power_gate_683b070a` | 182,528 × 181,019 | 41.107 ms | 803.79 / 803.33 (3 reps) | yes | yes |
| `linear_s1t_spread_gate_11e30ecd` | 182,528 × 181,019 | 41.142 ms | 803.10 / 802.53 (10 reps) | yes | yes |
| `linear_s1t_spread_gate_1b9c952c` | 182,528 × 181,019 | 41.117 ms | 803.58 / 802.94 (10 reps) | yes | yes |
| `linear_s1t_spread_gate_35a9a8b4` | 182,528 × 181,019 | 41.130 ms | 803.33 / 802.51 (10 reps) | yes | yes |
| `linear_s1t_spread_gate_b0d71717` | 182,528 × 181,019 | 41.088 ms | 804.15 / 802.76 (10 reps) | yes | yes |
| `linear_s1t_200k_gate_16c8ead6` | 200,000 × 200,000 | 50.297 ms | 795.28 / 795.01 (3 reps) | yes (89,875) | yes |
| `linear_s1t_genome_gate_2379dd16` | 168,903 × 167,560 (T4 × RB69, real genomes) | 35.670 ms | 793.4 / 793.4 (3 reps) | yes (141,166) | yes |

Every job also ran a small check phase (7,936 × 20,000, or 7,000 × 20,000 with a partial last band in the 200k job) in which the card's edit script was
compared with the host's walker step for step: identical in all of them. The power job and the four spread jobs took the reference score of the large phase from `--expect-score` (81,778, computed independently on a laptop with a C golden
model and Biopython, `linear/verify/gold_200k.py`) instead of recomputing it in the job; the first 181 kbp run and the 200k run used the in-job CPU reference, and the
200k score was also reproduced on the laptop.

## 2. Run-to-run spread

Six independent jobs on the 182,528 × 181,019 problem, same card and bitstream, within about 40 minutes (the fifth planned spread job was rejected
by the gate's limit of 6 jobs per hour):

| Statistic of the per-job best GCUPS | Value |
|---|---|
| mean ± standard deviation | **803.56 ± 0.37 GCUPS** (coefficient of variation 0.05 %) |
| range | 803.10 – 804.15 GCUPS |
| mean of the per-job medians | 802.85 ± 0.32 GCUPS |

The throughput is deterministic to a few tenths of a percent on this setup. It says nothing about other cards, other days, or temperature extremes.

## 3. Power

Job `linear_s1t_power_gate_683b070a`: after the timed repetitions the host relaunched the scoring kernel for 20 s (487 launches, 803.5 GCUPS in the loop,
kernel-only) while a thread read the card's sensors through XRT (`xrt::info::device::electrical`) every 100 ms; raw samples in `power_samples.txt`.

| Quantity | Value | Label |
|---|---|---|
| Board power while scoring | **38.4 W** average (38.2 – 38.6 W, standard deviation 0.09 W, 147 samples) | measured |
| Board power before the run | about 27 W (23 samples, range 21 – 35 W, noisy: sampled right after the buffer upload) | measured |
| **GCUPS per watt** | **20.9** (803.5 GCUPS / 38.4 W, whole board) | derived |
| GCUPS per watt above idle | about 69 (803.5 / (38.4 − 26.7)); depends on the noisy idle figure | derived |

What is measured: the card's input power, `power_consumption_watts` of XRT, which equals the sum of voltage × current of the 12 V PCIe and 3.3 V PCIe rails in
every one of the 183 samples (difference 0.00 W). Not measured: host or wall power, a breakdown between the fabric and HBM, thermal state.

## 4. Real genomes

Two public phage genomes from NCBI, [NC_000866.4](https://www.ncbi.nlm.nih.gov/nuccore/NC_000866.4) (Enterobacteria phage T4, 168,903 bp, the query) and
[NC_004928.1](https://www.ncbi.nlm.nih.gov/nuccore/NC_004928.1) (RB69, 167,560 bp, the reference), in `data/genomes/`. T4 contains three IUPAC ambiguity codes
(M, S, R at positions 56,143, 70,346 and 135,175); the host accepts only A, C, G, T, so `data/genomes/prepare_and_golden.py` replaces them by `A` and logs it
(`substitutions.txt`). The expected score was computed on a laptop from the prepared files with the C golden model and with Biopython: **141,166** (both).

| Quantity | Value | Label |
|---|---|---|
| Card kernel score | 141,166, equal to the laptop references | measured |
| Path | status 0, 180,109 steps, 1,357 cache fills, path score 141,166 = optimum | measured |
| Kernel time, best of 3 (median 35.676 ms) | 35.670 ms, **793.4 GCUPS** over the exact 2.83 × 10¹⁰ cells (801.5 counting the 43 whole bands, 170,624 rows) | kernel-only, measured; the second figure derived |
| Kernel + walk, readback | 48.564 ms (walk about 12.9 ms), 4.732 ms; end-to-end 531.0 GCUPS | measured |
| Composition of the alignment | 115,010 matches, 41,344 mismatches, 23,755 gap columns, about 64 % identity over 180,109 columns | derived from the score and the step count |

The kernel time follows the cell count, not the content: 793.4 GCUPS here against 803.4 for random sequences, the small difference being the partial last band (801.5 counted on whole bands).
The walker's fill count does depend on the data: a path that crosses every (band, tile) block once needs 43 × 31 − 13 = 1,320 fills (13 tiles of the last band are never entered);
the card made 1,357, so about 37 runs needed a second window. The cause was not examined (`docs/ARCHITECTURE.md` §7 describes the cache).


## 5. Not measured

* Different cards, other days, other host machines (spread above is one card in one afternoon).
* Wall power, or any CPU or GPU power (see [`BASELINES.md`](BASELINES.md)).
* Host-side packing and upload, which the end-to-end figure leaves out.
* Rebuilding the bitstream from this repository.
