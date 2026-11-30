# Systolic Needleman–Wunsch aligner on the Alveo U50, with on-card traceback

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Hardware](https://img.shields.io/badge/hardware-Alveo%20U50-orange)
![Tools](https://img.shields.io/badge/tools-Vitis%20HLS%202025.1%20%C2%B7%20XRT-lightgrey)
![Status](https://img.shields.io/badge/status-research%20prototype%2C%20measured%20on%20silicon-green)

A **3,968-PE systolic array** that aligns two genome-sized DNA sequences end to end on an FPGA: it computes the optimal
**global** (Needleman–Wunsch) score **and** the full alignment, and the traceback runs on the card too, so only a
2-bit-per-step edit script goes back to the host.

![Pipeline and headline numbers](docs/img/overview.svg)

**Why it matters.** Comparing two genomes exactly means filling a dynamic-programming table with one cell per pair of
positions: 4 × 10¹⁰ cells for two 200 kbp sequences. A CPU thread does about a billion cells per second; this card does about
800 billion, and recovers the alignment itself instead of only the score.

* **803.6 GCUPS** kernel-only (mean of 6 independent jobs, standard deviation 0.4) on 182,528 × 181,019, and **795.3 GCUPS** on an exact
  **200,000 × 200,000** alignment, measured on a real U50 (labels below).
* Board power 38.4 W while scoring, so **20.9 GCUPS per watt** (whole-board input power from the card's sensors, measured).
* Every score and path was checked against a CPU reference; the 200 kbp score was also checked with a second implementation and
  Biopython, and a real pair of phage genomes was aligned on the card (T4 × RB69 phages: score 141,166 equals the laptop golden, 793.4 GCUPS kernel-only).
* Everything a number comes from is in this repository: raw card output, the hardware ledger, the derivations and the verification harness.

**My role.** I set the goals and rules (traceback in every build; report kernel-only next to end-to-end; label measured against
projected), proposed several of the design ideas (five directions per byte, one memory port instead of 37, decoupling tiles from
memory channels, moving the traceback onto the card) and made the floorplan calls, one of which measured worse. AI coding agents
implemented and debugged between link jobs, ran the analyses and kept the notes. [`docs/ITERATIONS.md`](docs/ITERATIONS.md) §1.5 records who
decided what, with transcript references.

## Results

| Metric | Value | Label | Evidence |
|---|---|---|---|
| Throughput, 182,528 × 181,019 | **803.6 GCUPS** mean ± 0.4 over 6 independent jobs (range 803.1–804.2, best of 3 to 10 repetitions each) | **kernel-only, measured** | `results/linear_s1t_*gate_*`, [`docs/RESULTS.md`](docs/RESULTS.md) |
| Throughput, **200,000 × 200,000** (exact, partial last band) | **795.3 GCUPS** (50.297 ms, best of 3) | **kernel-only, measured** | `results/linear_s1t_200k_gate_16c8ead6/`, [`docs/RESULTS_200K.md`](docs/RESULTS_200K.md) |
| Real genomes, T4 × RB69 phage (168,903 × 167,560) | **793.4 GCUPS** (35.670 ms, best of 3); score 141,166 equals the laptop C golden and Biopython; 180,109-step path, about 64 % identity (derived) | **kernel-only, measured** | `results/linear_s1t_genome_gate_*/` |
| Whole call incl. on-card traceback and readback | 566.9 GCUPS (58.3 ms) and 562.2 GCUPS (71.2 ms) | **end-to-end as defined by the host program**; excludes host packing and upload | `results/linear_s1t_gate_35a63b96/`, `…_200k_…` |
| Board power while scoring | 38.4 W (idle about 27 W); **20.9 GCUPS/W** | measured with the card's sensors via XRT, whole-board input power | `results/linear_s1t_power_gate_683b070a/` |
| Array and clock | 3,968 PE (31 tiles × 128) at 205.3 MHz | routed clock after `v++` auto-scaling (target 300 MHz) | `docs/ITERATIONS.md` row 45 |
| Share of peak | 98.6 % (803.4 of 814.6) | peak = PE × clock, arithmetic | `docs/ARCHITECTURE.md` §5.1 |
| CPU, same sequences and scores | 0.94 GCUPS on one thread (35.1 s for the 182,528 × 181,019 pair); 18.6 GCUPS aggregate on 48 threads of a shared node | **measured, score only**, parasail | `results/baselines/`, [`docs/BASELINES.md`](docs/BASELINES.md) |
| Correctness | score equals the CPU reference and the path re-scores to the optimum on every card run | measured | `results/` |

Algorithm: Needleman–Wunsch (global), match +2, mismatch −1, gap −2, linear gap. Not Smith–Waterman. GCUPS = 10⁹ DP cell updates per second.
Published GPU and FPGA aligners are listed apart from these numbers in [`docs/BASELINES.md`](docs/BASELINES.md) (different workloads: local alignment with separate gap-open and gap-extend costs).

| Term | Meaning |
|---|---|
| PE | processing element: one row of the DP table, one cell per clock |
| tile | 128 PEs compiled as one module with its own HBM channel; 31 tiles make the array |
| wavefront | PE *i* is *i* cycles behind PE 0, so all cells of an anti-diagonal update in the same cycle |
| traceback | recovering the alignment itself by following stored directions from the last cell back to the first |
| HBM | the card's high-bandwidth memory (32 pseudo-channels, 316 GB/s) |

## How it works

1. **PEs keep score differences, not scores.** For these scores every difference between neighbouring DP cells is one of {−2, +1, +4}, so a PE
   holds 3 bits and its whole update is one 7-input lookup table (`linear/src/nw_wave_lut.h`). The proof and the 18 reachable cases are in
   [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) §3.
2. **Wavefront.** Only neighbours exchange data and no wire grows with the PE count. All 3,968 cells of an anti-diagonal update every cycle.
3. **Bands without draining.** The query is cut into bands of 3,968 rows. The bottom row of each band wraps back through an on-chip FIFO, so the next
   band starts right behind the previous one and the array never empties.
4. **Traceback on the card.** Directions are packed five per byte (base-3, 1.6 bits per cell) into HBM, one channel per tile. A walker on the same chip
   follows the optimal path back through that memory and returns only the edit script.

```mermaid
flowchart LR
  H["Host XRT<br/>packs q, r 2 bit/base"] -->|"mem BO"| M[("HBM 0..31")]
  M -->|"ref, query bands"| HEAD["head"]
  subgraph ARRAY["3968 PEs = 31 tiles x 128 PE, two SLRs"]
    direction LR
    HEAD --> T0["tile 0"] --> T1["tile 1"] --> TD["..."] --> T30["tile 30"] --> TAIL["tail"]
  end
  TAIL -->|"band boundary<br/>BRAM wrap FIFO"| HEAD
  T0 & T1 & T30 -->|"base-3 directions"| M
  M -->|"direction beats, fetched on demand"| WALK["on-card traceback walker"]
  WALK -->|"edit script (2 bit/step)"| H
```

## Roofline analysis

![Roofline of build S1t](docs/img/roofline.svg)

Operation = one DP cell update. Intensity = cell updates per byte moved to or from HBM; the only large HBM traffic is the direction write
(1.6055 bits per cell, so 4.98 cells per byte).

| Ceiling or point | Value | Label |
|---|---|---|
| Compute roof, 3,968 PE × 205.3 MHz | 814.6 GCUPS | peak (arithmetic) |
| Same array at the 300 MHz target | 1,190.4 GCUPS | not reached |
| HBM stack, 32 pseudo-channels × 9.875 GB/s | 316 GB/s | datasheet figure, not measured here |
| Ridge point | 2.58 cells/byte | derived |
| Kernel intensity | 4.98 cells/byte | derived from the stored layout |
| Measured | 803.4 and 795.3 GCUPS = 98.6 % and 97.6 % of the compute roof | measured |
| HBM traffic at the measured point | about 161 GB/s, 51 % of the stack | derived |

What it says:

* **The design is compute- and clock-bound, not memory-bound.** It sits 1.9× to the right of the ridge, and the stack has 1.94× bandwidth headroom at the
  routed clock. Even at the 300 MHz target the array would need 238 GB/s (75 %). More throughput has to come from the clock, which routed at 205.3 MHz
  against 300 MHz asked, not from memory.
* **Base-3 packing is a capacity lever, not a throughput lever.** With 2-bit directions the traffic would still fit under the roof (64 % of the stack at
  peak), but the 200,000 × 200,000 problem would need 311 MiB per tile in a 256 MiB HBM channel. Base-3 needs 249.8 MiB, which is why that size fits at all.
* **End-to-end sits below the roof because the walker is a serial latency path**, not a bandwidth one. In the 200 kbp run the walk (15.2 ms) and readback
  (5.7 ms) are 29 % of the 71.2 ms whole call. The cost model (about 5 cycles per step and 1,099 per cache fill) is in `docs/ARCHITECTURE.md` §7.

The figure is generated by `docs/img/make_roofline.py` (standard library only).

## Verification

* **On silicon:** the S1t build passed score and full-path checks on every card run: 7,936 × 20,000; 182,528 × 181,019 (six independent jobs);
  7,000 × 20,000 with a partial last band; 200,000 × 200,000; and the T4 × RB69 genome pair. On the small runs the card's edit script equals the host
  walker's step for step.
* **On a laptop, no FPGA tools** ([`docs/VERIFICATION.md`](docs/VERIFICATION.md), `make verify`): the PE-array model, both walkers and the real kernel source
  (compiled against stand-in `hls_stream`/`hls_task` headers) agree with a pure-Python DP, Biopython and the edit-distance identity on about 7,700 generated
  cases at each of 128, 512 and 3,968 PE, including every pair of strings of length ≤ 3. 14 of 14 planted bugs are caught. Replaying the host's random seeds
  reproduces the card's scores.
* **Not covered:** RTL timing and `hw_emu` (no Vitis on the verification machine), and op-for-op equality with the card on the large runs.

## Try it

```bash
make test                       # no FPGA tools: fetches the ap_int headers, runs the walker test, "13 cases, 0 failures"
QUICK=1 PY=python3 make verify  # reduced cross-check, about 2 min (needs: pip install biopython numpy); full run about 21 min

# With a U50, XRT and Vitis (details and expected output in docs/REPRODUCE.md):
make fetch-xclbin               # the measured bitstream, md5-checked release asset
make host && make bench XCLBIN=build/release/nw_tile_u50_hw.xclbin
```

Checked on macOS only. `make hw` (rebuilding the bitstream, hours of place-and-route) has not been re-run from this repository; the shipped bitstream was
recovered with `v++ --reuse_impl` after a scheduler time limit. See [`docs/REPRODUCE.md`](docs/REPRODUCE.md) and [`docs/ENVIRONMENT.md`](docs/ENVIRONMENT.md), "Known gaps".

## Repository map

| Path | What is in it |
|---|---|
| `linear/src/` | kernel (`kernel_tile_1b_s1t.cpp`), on-card walker (`wv_tb_walk.h`), PE lookup table, CPU golden model; [`README`](linear/src/README.md) is a reading guide (`linear` = linear gap penalty) |
| `linear/host/` | XRT host program and host-side traceback decoder |
| `linear/verify/` | laptop verification harness: case generator, independent judge, mutation tests, silicon replay |
| `linear/baselines/` | the CPU baseline (parasail) |
| `data/genomes/` | the two public phage genomes (NCBI) used for the real-data run, with checksums and expected scores |
| `results/` | raw card output (`linear_s1t_*gate_*`), the 34-row hardware ledger, baselines, verification reports |
| `docs/` | [map](docs/README.md): results, baselines, reproduction, architecture and proofs, verification, build history |

## How it was built

The design was reached by iterating on place-and-route results: 47 link attempts over about 91 hours of cluster time (tile size, tile count, floorplan, band
scheduling, direction packing). The search was guided by hand, one result, one diagnosis, one next change; there is no automatic search harness. Who decided
what, and the dead ends (a first design with a 108 MHz clock, a lopsided die split that measured worse), are in `docs/ITERATIONS.md`.

## Limits and open items

* Global alignment only; the three-value property of the differences is specific to the +2 / −1 / −2 scoring set.
* Spread is over one card in one afternoon (6 jobs); not across days or cards. Power is whole-board input power from the card's sensors, not wall power.
* The CPU baseline is score-only, on a shared node, over independent pairs; there is **no measured GPU baseline** (the cluster's GPUs are NVIDIA A16; none was run).
* The routed clock (205.3 MHz) is well below the 300 MHz target; why S1t routes slower than the earlier 246.5 MHz build is not isolated.
* Capacity: about 202 kbp for a square problem (one 256 MiB HBM channel per tile).
* No CI: GitHub refused to start a workflow run because of a billing lock on the account.

License: [MIT](LICENSE). Author: [logicthread](https://github.com/logicthread).
