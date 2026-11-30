#!/usr/bin/env python3
"""Print the run table and spread statistics used in docs/RESULTS.md, from results/*/metrics.txt.
Usage: scripts/summarize_results.py   (stdlib only)"""
import glob, os, statistics as st
def load(p):
    d = {}
    for l in open(p):
        k, _, v = l.strip().partition(" ")
        d[k] = v
    return d
runs = []
for d in sorted(glob.glob(os.path.join(os.path.dirname(__file__), "..", "results", "linear_s1t_*gate_*"))):
    m = os.path.join(d, "metrics.txt")
    if not os.path.exists(m): continue
    x = load(m); x["dir"] = os.path.basename(d); runs.append(x)
print(f"{'folder':44s} {'m':>8s} {'n':>8s} {'kernel ms':>10s} {'GCUPS min':>10s} {'GCUPS med':>10s} pass")
for x in runs:
    print(f"{x['dir']:44s} {x['perf_m']:>8s} {x['perf_n']:>8s} {x['perf_kernel_ms_min']:>10s} {x['perf_gcups_min']:>10s} {x['perf_gcups_med']:>10s} {x['pass']}")
same = [float(x["perf_gcups_min"]) for x in runs if x["perf_m"] == "182528"]
spread = [float(x["perf_gcups_min"]) for x in runs if x["dir"].startswith("linear_s1t_spread")]
for name, v in (("182,528 x 181,019, all independent jobs", same), ("spread jobs only (10 repetitions each)", spread)):
    if len(v) > 1:
        print(f"{name}: n={len(v)} mean {st.mean(v):.2f} sd {st.stdev(v):.2f} min {min(v):.2f} max {max(v):.2f} GCUPS (best-of-reps per job)")
