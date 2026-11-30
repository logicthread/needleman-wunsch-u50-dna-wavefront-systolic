# BASELINES — is 803 GCUPS good?

Two kinds of numbers, kept apart on purpose: **measured here** (CPU, same sequences, same scoring) and **published** (other
hardware, other workloads, copied from the cited pages). No published number is mixed into a measured column, and no ratio is
computed against a published figure.

## 1. CPU, measured here

Tool: [parasail](https://github.com/jeffdaily/parasail) (SIMD, C library from the `parasail` 1.3.4 pip wheel), global alignment,
`parasail_nw_scan_32`, match +2, mismatch −1, open = extend = 2 (a gap of length k costs 2k), **score only**.
Sequences: the same xorshift32 generator and seeds as the card host. Code: `linear/baselines/cpu_parasail.c`, job script
`linear/baselines/run_cpu.sbatch`, raw output `results/baselines/cpu_parasail.txt`.

Machine: cluster node, Intel Xeon Gold 6226 @ 2.70 GHz (4 sockets, 96 logical CPUs), **shared** with other users (load average
about 26 during the run); the job got 48 cores through Slurm. An exclusive node was queued for hours, so these are numbers
for a busy node and an idle one would likely do better.

Correctness of the baseline itself:
* `nw_scan_32` equals the repo's golden model on 40 of 40 small pairs, and on the two big problems it returns the same scores as the card
  (**81,778** and **89,875**).
* `nw_striped_32` and `nw_striped_64` of this wheel differed from the golden model by 3 on 2 of 40 pairs. Biopython agrees with the golden
  model on both pairs (−152 and −18), so the striped variants were not used. Not investigated further.

| What | Result | Label |
|---|---|---|
| One 182,528 × 181,019 pair, 1 thread | 35.122 s, 0.941 GCUPS, score 81,778 | measured, score only |
| One 200,000 × 200,000 pair, 1 thread | 41.962 s, 0.953 GCUPS, score 89,875 | measured, score only |
| Independent 60,000 × 60,000 pairs, 1 / 2 / 4 / 8 threads | 1.68 / 3.42 / 6.55 / 12.70 GCUPS aggregate (median of 3) | measured |
| same, 16 / 32 / 48 threads | 15.56 / 15.84 / 18.58 GCUPS aggregate (median of 3, 3, 6) | measured |

Derived, same problem, with the caveats below: the card's kernel needs 41.1 ms for the 182,528 × 181,019 problem against 35.1 s for one
CPU thread, and its 803.4 GCUPS is about 43 times the best CPU aggregate here (18.6 GCUPS median, 48 threads).

Caveats that matter:
* The CPU number is a **throughput over independent pairs**; parasail does not split one alignment across threads, and no multithreaded
  single-pair CPU aligner was measured. A blocked-wavefront CPU code could do better on a single pair.
* **Score only** on the CPU. The card's kernel always writes traceback directions as it scores and the same job also walks the path.
  A CPU traceback of this size needs O(m·n) memory: 8.3 GB at 2 bits per cell, 6.6 GB with the card's base-3 packing.
* Aggregate scaling flattens after 16 threads on this shared node (memory bandwidth and other users' load are likely, not checked).
* No CPU power was measured, so there is no CPU GCUPS/W.

## 2. Published numbers (not measured here, not like-for-like)

| System | Workload | Reported | Source |
|---|---|---|---|
| SWIFOLD, Intel Arria 10 GX, OpenCL (2018) | Smith-Waterman (**local**), separate gap-open and gap-extend costs, long DNA (largest case 67 M bases); traceback not stated | average 125 GCUPS, peak 268.83 GCUPS (best kernel) | [Rucci et al., BMC Syst Biol 12(Suppl 5):96](https://pmc.ncbi.nlm.nih.gov/articles/PMC6245597/), doi 10.1186/s12918-018-0614-6 |
| same paper, CPU | 2 × Xeon E5-2670; best of MASA/OpenMP, SSW, Parasail | 0.5, 2.42 and 1.3 GCUPS | same paper |
| same paper, GPU | local alignment on GTX 1080: CUDAlign, SW# | CUDAlign average 124.44, peak 297.05 GCUPS; SW# average 124.40, peak 255.89 GCUPS | same paper |
| CUDAlign 4.0, multi-GPU (IEEE TPDS 2016) | exact Smith-Waterman (**local**) with traceback, human and chimpanzee chromosome 5 (180 MBP × 183 MBP) | 10,370 GCUPS on 384 GPUs, 53 min 8 s (GPU model from the authors' README: Tesla M2090); about 27 GCUPS per GPU (derived) | [paper record](https://upcommons.upc.edu/entities/publication/c9769dd5-6b70-4f9d-825f-3415f15a6b81/full), [MASA-CUDAlign README](https://github.com/edanssandes/MASA-CUDAlign) |

How to read them: these are **local** alignments with separate gap-open and gap-extend costs on other devices, which costs more per cell than the
global, linear-gap recurrence here, so the figures say where the field is, not who wins. The closest single-device FPGA figure I could
verify (SWIFOLD, about 270 GCUPS peak) is the same order of magnitude as this design's 803 GCUPS, and the closest GPU result for
megabase sequences with traceback (CUDAlign 4.0) needed hundreds of GPUs to reach 10 TCUPS.

Looked at and **excluded**: HyMATCH (3,440.6 GCUPS on an Alveo U280) is hyperdimensional pattern matching, not dynamic-programming
alignment; DP-HLS (arXiv 2411.03398) reports alignments per second, not GCUPS.

## 3. What is missing

* **No measured GPU baseline.** The cluster's GPUs are NVIDIA A16 cards; building a megabase aligner (CUDAlign) was not attempted.
* No power figure for any CPU or GPU, so no cross-platform GCUPS/W. The card's own figure is in [`RESULTS.md`](RESULTS.md).
* No published figure for **global** alignment of 200 kbp sequences with traceback on an FPGA was found; if you know one, add it here.
