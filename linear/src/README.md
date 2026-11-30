# linear/src — reading guide

`linear` means **linear gap penalty** (match +2, mismatch −1, gap −2). Everything here is the S1t design.

| File | Role |
|---|---|
| `kernel_tile_1b_s1t.cpp` | the accelerator kernel: head, 31 tiles of 128 PEs, tail, direction writers, top level that calls the walker |
| `wv_tb_walk.h` | on-card traceback walker (called from the kernel's top level) |
| `nw_wave_lut.h` | the PE as a 128-entry lookup table (generated; `nww_lut_selfcheck()` checks it against the arithmetic) |
| `nw_wave.h`, `nw_wave.c` | the recurrence in difference form and a C model of the PE array (used by the tests, not by the kernel) |
| `nw_ref.c`, `nw.h` | the CPU golden model (row-major DP) and the scoring constants |

## Start here in `kernel_tile_1b_s1t.cpp`

The file is 2,238 lines because it also keeps the experimental tile variants V1–V11 of the band-scheduling search
(`#if S1C_VAR == …`). **The shipped build uses `S1C_VAR` = 12**; the other branches are history and are not compiled.
The file is left untouched on purpose: its md5 is what ties it to the bitstream, and `docs/` cite it by line number.

| Stage | Lines (as cited in `docs/ARCHITECTURE.md`) |
|---|---|
| one tile: PE loop, direction packing (variant 12) | 488–581 |
| head task (emits one link token per cycle) | 1325–1382 |
| tail task (band wrap and the score) | 1389–1414 |
| direction writer (FIFO to one HBM channel) | 1470–1479 |
| ring: streams and tasks | 1487–1832 |
| top level `nw_tile_u50` | 1839–2236 |

Build macros of the shipped kernel are in the root `Makefile` (`DEFS`) and `docs/ENVIRONMENT.md`.
