#!/bin/bash
#SBATCH --job-name=nwcpu
#SBATCH --nodes=1
#SBATCH --cpus-per-task=48
#SBATCH --mem=48G
#SBATCH --time=00:40:00
# CPU baseline on a SHARED node with 48 cores allocated (an exclusive node was queued for hours); node load is printed at the start. Needs: pip install parasail (wheel ships libparasail.so + headers) into $VENV.
# Add `#SBATCH --account=<your account>` if your cluster needs one. Override VENV, ROOT (this repo's linear/ directory) and OUT as needed.
set -e
VENV=${VENV:-$HOME/venv-parasail}
P=$(echo $VENV/lib/python3.*/site-packages/parasail)
ROOT=${ROOT:-$HOME/nw-fpga-u50/linear}
OUT=${OUT:-$PWD/cpu_baseline}; mkdir -p $OUT; cd $OUT
echo "node $(hostname) $(date -u +%FT%TZ)"; lscpu | grep -E "Model name|^CPU\(s\)|Thread|Socket|MHz|L3"; uptime
# the wheel's libparasail.so has SONAME libparasail.so.8: give the loader that name
mkdir -p lib && ln -sf $P/libparasail.so lib/libparasail.so.8
gcc -O2 -pthread -I$P/include -I$ROOT/src $ROOT/baselines/cpu_parasail.c $ROOT/src/nw_ref.c -o cpu_parasail -L$P -lparasail -Wl,-rpath,$PWD/lib
./cpu_parasail check
echo "== one FPGA-sized pair, one thread (expect score 81778)"
./cpu_parasail pair 182528 181019 12346
echo "== exact 200k x 200k, one thread (expect score 89875)"
./cpu_parasail pair 200000 200000 12346
N=$(nproc)
echo "== aggregate throughput over independent 60k x 60k pairs, nproc=$N"
for T in 1 2 4 8 16 32 48 64 96 128; do [ $T -le $N ] && ./cpu_parasail scale 60000 60000 $T 3; done
[ $N -gt 1 ] && ./cpu_parasail scale 60000 60000 $N 3
echo done
