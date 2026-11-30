# WORKLOG

Running record. Newest entries last. Every claim cites a file; `UNKNOWN` says what would settle it.

## 2026-11-25 — Step 1: isolate and make shareable

### What was done
1. Located the original workspace: `~/fpga/` on the author's Mac (23 GB, several projects).
   It is **read-only evidence**; nothing in it was edited, moved or deleted
   (checked: no file under `nw_myers/` modified in the 30 min after copying).
2. Created this repo (copies only) and a private evidence folder **outside** the repo
   (`nw-fpga-u50-evidence/`: notes, ledgers, hardware-run outputs, reports; symlinks to the
   large archives and to the agent transcripts). The evidence folder is never committed.
3. Selected files for the presented variants (see "What was copied").
4. Scrubbed (see "Scrub report").
5. Wrote `Makefile`, `scripts/env.sh`, `linear/tools/gen_link_cfg.py`, `docs/ENVIRONMENT.md`, `README.md`.

### Findings that differ from what I was told (files win)
| Told | Files say | Source |
|---|---|---|
| "Smith-Waterman accelerator" | **Needleman–Wunsch, global alignment.** A small separate Smith–Waterman project exists (`dna_wavefront`, score-only, one commit) but it is not this design. | `nw_myers/HANDOVER.md:3`, `nw_myers/README.md:1`; `dna_wavefront/NOTES.md:1` |
| "870 GCUPS, ~230 MHz, peak 913" | The string 870 / 913 / 230 MHz appears **nowhere** in notes, ledgers or INFLIGHT/HANDOVER. Measured: S1 878.6 @ 246.5 MHz (host traceback); S1t 803.4 @ ≈205 MHz (**on-card traceback**). 3968 × 230 MHz = 912.6, so the 913 looks like arithmetic from a 230 MHz assumption — origin **UNKNOWN**. | `results/ledgers/linear.csv`; `grep` over `NOTES.md`, `INFLIGHT.md`, `HANDOVER.md` found no match |
| "181 kbp × 180 kbp" | Reference 181,019; query padded to 182,528 (46 bands × 3968). GCUPS is computed on the padded 182,528 × 181,019 = 33.04 G cells. For S1t the logs give only the padded figure; on the true 181,019² it would be 803.4 × 181019/182528 ≈ 796.8 (**computed here, not in any log**; the S1c ledger rows do state both, e.g. 822.8 padded / 816.0 true). | `results/linear_s1t_gate_35a63b96/results.csv` |

### What was copied (variant S1t = on-card traceback)
* `linear/src`: `kernel_tile_1b_s1t.cpp` (top `nw_tile_u50`), `wv_tb_walk.h` (on-card walker),
  `nw_wave.{c,h}`, `nw_wave_lut.h`, `nw_ref.c`, `nw.h`.
* `linear/host`: `nw_gate_host.cpp` (XRT host), `nw_host_traceback.{c,h}` (host walker / decoder).
* `linear/cfg`: HLS configs, link cfg of the S1t build (recovered from the archived workspace
  tarball: `tile_link_tb3968_1bt.cfg`), `pblock_3968c.tcl`.
* Left out: all `.xclbin/.xo`, `_x/`, `_xl/`, `.ipcache/`, `.Xil/`, logs, `*.rejected`, `*.bak`,
  `*.pre_*` variants, other kernel generations (S1, S1c, S1c2, 1b, v1–v3), the other 17 build dirs.
* Result evidence in-repo (small, no personal data): `results/linear_s1t_gate_35a63b96/`,
  `results/ledgers/linear.csv`.

### Scrub report
Searched the repo for user names, university/host names, absolute paths, license-server
strings, e-mail-like strings, tokens/keys/passwords.
| Found | Where | Action |
|---|---|---|
| Cluster login/roll-number path `/home/<id>/fpga/nw_myers/pblock_3968c.tcl` | `linear/cfg/tile_link_tb3968_1bt.cfg` | replaced by `@PBLOCK_TCL@`; `make` generates the real cfg with `gen_link_cfg.py` |
| `$HOME/fpga/nw_myers/...` | `linear/scripts/build_host.sh`, `verify_hls.sbatch` | now relative to the repo root |
| Scheduler node exclusion `--exclude=node05` | 5 sbatch/shell scripts | removed |
| `/scratch/$USER/...` | 3 scripts | `${SCRATCH_DIR:-${TMPDIR:-/tmp}}` |
| Cluster Vitis path and licence server (`env.sh` of the original) | **not copied**; `scripts/env.sh` is a placeholder template | — |
| Secrets, tokens, API keys, passwords, e-mail addresses | **none found** (hits for "token" are DP data tokens) | — |
Still present deliberately: the platform name `xilinx_u50_gen3x16_xdma_5_202210_1`, tool versions.
Not scanned: git history (fresh repo), the evidence folder (private).

### What runs where
* **Verified on this Mac:** `make test` → walker 13/13 cases. This is the "small alignment" check.
* **Not possible here:** `sw_emu`, `hw_emu`, `hw`, `run`, `bench` — no Vitis, XRT or card on
  this machine. `Makefile` targets are transcribed, not executed. **This is why Step 1 item 7
  ("builds to sw_emu") is not met**; it needs a machine with Vitis 2025.1.

### Open questions
1. Which clock/GCUPS did the "870 @ 230 MHz / 913 peak" come from? (Perhaps a projection or
   a different conversation. Settled by: you telling me, or a build I have not found.)
2. ~~Exact `v++` macro list of the S1t compile (job 113498). Inferred in `Makefile`.~~ **Resolved in Step 2**: read from the build's `nw_tile_u50.xo.compile_summary`; identical to the Makefile `DEFS`.
3. ~~Scope of `end-to-end 566.9 GCUPS`~~ **Resolved in Step 3** (`ARCHITECTURE.md` §7, `nw_gate_host.cpp:334-353,496`): one `run.start()…wait()` with the walk enabled (kernel + walk, 54.921 ms) + device→host readback of descriptor and ops (3.363 ms) = 58.28 ms. Excludes host packing, buffer allocation, the 0xFF pre-fill/upload of the direction buffers, and the host→device upload of the two sequences.
4. Does `sw_emu` work with `hls::task` at all? Never tried.
5. Repo name, license, private/public — resolved: MIT, public, name chosen.

### 2026-11-25 — publication decisions (user)
* Headline build: **S1t** (on-card traceback); README states the S1t figures.
* Repo: `needleman-wunsch-u50-dna-wavefront-systolic`, **public**, MIT, copyright holder `logicthread`.
* Commit history rewritten once to the GitHub handle with a GitHub noreply address (placeholder author removed).

## 2026-11-28 — Step 2: forensics (`docs/ITERATIONS.md`)

### What was done
1. Read the whole of `NOTES.md` (83 sections), `INFLIGHT.md`, `HANDOVER.md`, the hardware ledger
   and the 429 user messages in the transcripts (timestamps are UTC; logs are IST).
2. Parsed all 39 `tblink_*.log` link logs plus the S1t log (from the workspace tarball) for:
   header, source md5, csim-gate result, `AUTO-FREQ-SCALING`, first fatal error, start/end time.
   Parsed the harvested Vivado reports of every build that has them (kernel WNS from the Intra
   Clock Table, kernel utilisation, SLR CLB %, SLL counts) and compared them with the notes.
3. Wrote `docs/ITERATIONS.md`: 47 build attempts, answers to the seven forensic questions,
   narrative, frontier table, list of places where files and notes disagree.

### Findings that differ from what the notes say (files win)
* **Job 105278** (first 3072-PE link) failed with an **OOM kill** during synthesis
  (`Detected 1 oom-kill event(s)`); the notes never mention it.
* **N68** mislabels SLR totals as kernel LUT (kernel is 281,836 LUT, not 277,966 + 173,699).
* The ledger rounds clocks (213/214/205/180); logs say 213.9/214.4/205.3 and **183.7** for the
  seam10+fan-out build (not 180). S1c efficiency is 96.9 %, not 97.3 %.
* 2048 @ 300 kernel WNS is +0.044; the "+0.009" in the notes belongs to `hbm_aclk`.
* The macro list of the S1t compile (open question 2) is now **confirmed** from the xo's
  compile summary; the Makefile `DEFS` match it.
* Build-node OS recovered from Vivado headers (Rocky 8.9 / CentOS Stream 8).

### What could not be settled (UNKNOWN, in `ITERATIONS.md`)
Transcripts start 2026-10-09T22:53Z, so who decided the Myers-era design choices, why the
2048 @ 280 link 105168 was cancelled 14 min before completion, and who chose the 270 MHz ask
of 107868 are not in evidence. The 107868 kernel clock capability is unresolved: `N64` and `N65`
read the same −0.17 ns differently and the raw report shows a 10 ns period.

### Counts corrected for the README
20 retained `link_tb_*` build directories + `relink_3072_300`; 39 link logs + S1t's log +
2 recovery logs; 47 build attempts in total.

### Publication
Nothing pushed yet for Step 2. `ITERATIONS.md` quotes the user's own messages (short
quotations) as evidence of who decided what; review before pushing.

## 2026-11-28 — Step 3: architecture (`docs/ARCHITECTURE.md`)

### What was done
1. Read the live kernel (`kernel_tile_1b_s1t.cpp`: ring, head, tile V12, tail, feed/qload, dirwriter, top),
   the table (`nw_wave_lut.h`), the model header (`nw_wave.h`), the walker (`wv_tb_walk.h`), the
   host timing code (`nw_gate_host.cpp`) and the gate output.
2. Wrote `docs/ARCHITECTURE.md`: block diagram + code map with `file:line`, the delta recurrence
   with a four-lemma proof (mod-3 congruence, lower bound, upper bound, closure) and the 18-case
   PE table, bit widths, per-cycle dataflow, banding/boundary handoff, peak-to-measured waterfall,
   base-3 layout and memory math, on-card walker cost model, physical limits, glossary.
3. Recomputed with scratch Python (not committed): brute-force DP (3,000 random tables,
   1.24 M cells) gives deltas {−2, 1, 4}, e ∈ {−1, 2}, 0 violations of H ≡ i+j (mod 3); the 128-entry
   LUT equals the arithmetic; sizes: 3,342,322 beats = 204.0 MiB per tile, 6.631 GB total.

### Findings (files win)
* **g is 640, not 0**, at 181 kbp for the shipped variant (`WV_GAP_OF`, `WV_BWIN`); the header
  comment `:14-20` is stale. Stride S = 181,659.
* Model of the kernel: 8,360,539 cycles = 40.72 ms → 811.35 GCUPS; measured 41.127 ms (803.4).
  0.6 % of the gap is UNKNOWN.
* Only 18 of the 128 table entries are ever indexed; the file comments say "98 reachable"
  (7 × 7 × 2 for the measured range before the 3-value property was found).
* Capacity: the binding limit is one 256 MiB pseudo-channel per tile: ≈ 202 kbp square (derived).
* Open question 3 (scope of the end-to-end figure) is **resolved** (see list above).

### Not done
No cycle-accurate simulation of the 3,968-PE kernel; no re-run on the card.

## 2026-11-28 — Step 4: verification (`docs/VERIFICATION.md`, `linear/verify/`)

### What was done
1. Built a laptop harness (`linear/verify/`): deterministic case generator (~7,700 cases per array size, incl. every pair of strings of length ≤ 3),
   a driver for the repo's models (C golden, PE-array model, host walker, on-card walker), a driver for the **real kernel source** compiled
   against ~60-line stand-ins for `hls_stream.h` / `hls_task.h`, and a judge that compares with independent references
   (pure-Python DP incl. full direction matrix, Biopython, Levenshtein identity) and re-scores the walker's ops itself.
2. Ran it at 128 / 512 / 3,968 PE (models) and 512 / 3,968 PE (kernel): 0 failures (§3, §4 of VERIFICATION.md).
3. Replayed both silicon runs with the host's xorshift seeds: scores and the check run's walker counts match the card (§6).
4. Negative controls: 14 planted bugs, 14 caught; one equivalent mutant survives, confirming "18 of 128 entries reachable" (§7).

### Findings (files win)
* **My own harness bug**: "model not run" marker −9 collided with a legal score; 5 of 230 random cases skipped checks until a count mismatch exposed it. Fixed and the whole run repeated.
* Archived Vitis evidence is thinner than "hundreds of cases": 22 / 23 csim cases, 5 RTL cosim cases at 512 PE (summary in `results/verification/vitis_archived_s1t_summary.txt`).
* `nw.h` / `nw_ref.c` still document the earlier Myers design and declare functions that are not in this repo.
* `K6 n=NMIN g=0` label in the testbench is stale (g = 640).

### Not done / UNKNOWN
* parasail not built (needs autotools or a source build from GitHub; not approved). SSW is a local aligner and cannot check a global score.
* No Vitis here: `hw_emu`, `sw_emu`, RTL cosim at 3,968 PE not run.
* Card op stream was not saved: op-for-op equality with silicon UNKNOWN (settle with an md5 of the ops buffer in the host).
* The perf run's 198,650 steps / 1,426 fills are not replayed (needs a 33 GB direction matrix).

## 2026-12-01 — 200,000 × 200,000 run on the card (`docs/RESULTS_200K.md`)

### What was done
1. Host: added `--check-m`, `--perf-m` (exact query length) and `--devonly-perf` (device-only direction buffers in the perf phase) to `linear/host/nw_gate_host.cpp`.
2. Built the host on a cluster compute node, submitted the archived S1t xclbin (md5 `30c0725b…a8`) through the course gate: one job, 150.5 s of the 300 s cap.
3. Computed the expected scores independently on the laptop from the same seeds (C golden and Biopython, `linear/verify/gold_200k.py`) before reading the card result.

### Findings
* 200,000 × 200,000: score 89,875 on the card = in-job CPU reference = laptop C golden = Biopython; card path re-scores to the optimum; 795.3 GCUPS kernel-only, 562.2 end-to-end.
* First silicon run with a partial last band (check m = 7,000): card ops identical to the host walker.
* Walker fills 1,563 = 51 × 31 − 18 tiles the path never enters: matches the geometry.

### Not done
* One job only: no spread. Op-for-op equality with the host walker was checked on the small partial-band case, not on the 200 kbp run.
* `--devonly-perf` skips the 0xFF pre-fill in the perf phase.

## 2026-12-01 — Recruiter-facing README and roofline analysis

### What was done
1. README rewritten: one-screen summary, results table with labels (now including the 200,000 × 200,000 run), how it works, roofline analysis,
   verification summary, quick start, repository map, honest limits.
2. Roofline: `docs/img/make_roofline.py` (stdlib only) draws `docs/img/roofline.svg`. Compute roof 814.6 GCUPS (3,968 × 205.3 MHz), HBM 316 GB/s (datasheet),
   kernel intensity 4.98 cells/byte (1.6055 bits per cell), ridge 2.58; measured points sit on the compute roof (98.6 % and 97.6 %); about 161 GB/s of HBM traffic (51 %, derived).
3. Derived finding: 2-bit directions would need 311 MiB per tile at 200,000 × 200,000 (channel: 256 MiB); base-3 (249.8 MiB) is what makes that size fit.

### Notes
* The README no longer carries the note about the unsupported "870 GCUPS / 230 MHz / 913 peak" figure; it stays documented in the first worklog entries and is not used anywhere as a result.
* Study notes (`LEARN.md`, `INTERVIEW.md`, `CHEATSHEET.md`) are kept out of version control on purpose (local exclude).

### Not done
* HBM bandwidth is the datasheet value; no bandwidth measurement on the card. No CI workflow (the laptop checks were only run on macOS).

## 2026-12-01 — Scorecard work: spread, power, real genomes, CPU baseline, reproducibility

### What was done
1. Host (`linear/host/nw_gate_host.cpp`): `--expect-score` (reference from an independent laptop run), `--q-fasta/--r-fasta` (real inputs), `--power-secs` (XRT electrical sensors during a scoring loop).
2. Card, same S1t bitstream, six independent 182,528 × 181,019 jobs: 803.56 ± 0.37 GCUPS kernel-only (range 803.10–804.15); a fifth spread job was rejected by the gate (6 jobs per hour).
3. Power: 38.4 W while scoring (idle about 27 W) → 20.9 GCUPS/W; the reported watts equal the 12 V + 3.3 V PCIe rail V×I in all 183 samples.
4. Real genomes (T4 × RB69, NCBI): score 141,166 = laptop C golden = Biopython; 793.4 GCUPS kernel-only; 1,357 fills against 1,320 for a path that crosses each (band, tile) block once (cause not examined).
5. CPU baseline (parasail, shared 48-core allocation): 0.94 GCUPS single thread on the 181 kbp pair, 18.6 GCUPS aggregate at 48 threads; the striped variants of the pip wheel differ from the golden model on 2 of 40 pairs, the scan variants do not.
6. Published numbers (SWIFOLD, CUDAlign 4.0) read from the sources and listed apart in `docs/BASELINES.md`; HyMATCH excluded (pattern matching, not alignment).
7. Repo: `make test` works from a clean clone (the stock ap_int headers do not compile with Apple clang 17; `scripts/fetch_ap_int.sh` pins the commit and applies a two-line fix); `nw.h` cleaned; reading guide for the kernel; docs map; reproduction guide; overview figure; release asset target.

### Findings
* The README's old quick-start (`git clone` the ap_int headers, then `make test`) did not work on current macOS: found by cleaning the clone, fixed.
* GitHub Actions could not run (account billing lock), so no CI; the workflow was removed rather than left permanently red.

### Not done
* No measured GPU baseline (cluster GPUs are NVIDIA A16; a megabase aligner was not built).
* Spread is one card in one afternoon. Power is board input power, not wall power. CPU numbers are from a shared node.
* The kernel source was left untouched (its md5 ties it to the bitstream); `linear/src/README.md` explains the dead variants instead.
