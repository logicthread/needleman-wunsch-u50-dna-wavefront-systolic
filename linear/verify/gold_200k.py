import sys, subprocess, json, time
from Bio import Align
def gen(seed, m, n):
    rs = seed & 0xffffffff
    def rnd():
        nonlocal rs
        rs ^= (rs << 13) & 0xffffffff; rs ^= rs >> 17; rs ^= (rs << 5) & 0xffffffff
        return rs
    q = bytes(rnd() & 3 for _ in range(m)); r = bytes(rnd() & 3 for _ in range(n))
    return q, r
al = Align.PairwiseAligner(); al.mode = 'global'; al.match_score = 2; al.mismatch_score = -1
al.open_gap_score = -2; al.extend_gap_score = -2
out = {}
for name, seed, m, n in [("check", 12345, 7000, 20000), ("perf", 12346, 200000, 200000)]:
    q, r = gen(seed, m, n)
    open(f"{name}_q.bin", "wb").write(q); open(f"{name}_r.bin", "wb").write(r)
    t = time.time(); c = int(subprocess.check_output(["./gm", f"{name}_q.bin", f"{name}_r.bin"]).decode()); tc = time.time() - t
    t = time.time(); b = int(al.score(q.translate(bytes.maketrans(bytes(range(4)), b"ACGT")).decode(), r.translate(bytes.maketrans(bytes(range(4)), b"ACGT")).decode())); tb = time.time() - t
    out[name] = {"m": m, "n": n, "seed": seed, "c_golden": c, "c_s": round(tc, 1), "biopython": b, "bio_s": round(tb, 1)}
    print(name, out[name], flush=True)
json.dump(out, open("gold.json", "w"), indent=1)
