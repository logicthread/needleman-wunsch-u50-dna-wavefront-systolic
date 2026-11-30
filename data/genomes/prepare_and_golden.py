#!/usr/bin/env python3
"""Prepare the two phage genomes for the card and compute the expected scores on a laptop.
Non-ACGT letters (IUPAC codes) are replaced by 'A' and logged; the host refuses anything else.
Usage: prepare_and_golden.py  (needs Biopython; builds the C golden from linear/src into a temp dir)
Writes *_acgt.fa, substitutions.txt and golden.json next to this script."""
import json, os, subprocess, sys, tempfile, time
from Bio import Align
here = os.path.dirname(os.path.abspath(__file__))
src = os.path.join(here, "..", "..", "linear")
def read(fn):
    hdr, seq = None, []
    for l in open(os.path.join(here, fn)):
        if l.startswith(">"): hdr = hdr or l.strip(); continue
        seq.append(l.strip().upper())
    return hdr, "".join(seq)
subs, out = [], {}
for name, fn in (("query", "NC_000866.4.fa"), ("reference", "NC_004928.1.fa")):
    hdr, s = read(fn); fixed = []
    for i, c in enumerate(s):
        if c not in "ACGT": subs.append(f"{fn} position {i + 1}: {c} -> A"); c = "A"
        fixed.append(c)
    s = "".join(fixed); out[name] = s
    with open(os.path.join(here, fn.replace(".fa", "_acgt.fa")), "w") as f:
        f.write(hdr + " (non-ACGT replaced by A)\n")
        for i in range(0, len(s), 70): f.write(s[i:i + 70] + "\n")
open(os.path.join(here, "substitutions.txt"), "w").write("\n".join(subs) + "\n")
tmp = tempfile.mkdtemp()
gm = os.path.join(tmp, "gm")
subprocess.check_call(["cc", "-O2", "-I", os.path.join(src, "src"), os.path.join(src, "verify", "gold_200k_gm.c"), os.path.join(src, "src", "nw_ref.c"), "-o", gm])
enc = {"A": 0, "C": 1, "G": 2, "T": 3}
for k in ("query", "reference"):
    open(os.path.join(tmp, k + ".bin"), "wb").write(bytes(enc[c] for c in out[k]))
t = time.time(); c = int(subprocess.check_output([gm, os.path.join(tmp, "query.bin"), os.path.join(tmp, "reference.bin")])); tc = time.time() - t
al = Align.PairwiseAligner(); al.mode = "global"; al.match_score = 2; al.mismatch_score = -1; al.open_gap_score = -2; al.extend_gap_score = -2
t = time.time(); b = int(al.score(out["query"], out["reference"])); tb = time.time() - t
res = {"m": len(out["query"]), "n": len(out["reference"]), "c_golden": c, "biopython": b, "c_s": round(tc, 1), "bio_s": round(tb, 1), "substitutions": len(subs)}
json.dump(res, open(os.path.join(here, "golden.json"), "w"), indent=1); print(res)
