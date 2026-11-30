#!/usr/bin/env bash
# Fetch the open-source ap_int headers (Xilinx HLS_arbitrary_Precision_Types, Apache-2.0) into
# third_party/ at the commit this repository was tested with, and apply one two-line fix.
# Why the fix: upstream ap_int_special.h / ap_fixed_special.h forward-declare `template<class T> class complex;`
# at global scope, which is ambiguous with std::complex under current libc++ (Apple clang 17) and breaks
# every host-side build. Including <complex> at the top of both files and dropping that line is what the verified runs used.
# Idempotent: safe to run again.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
D="$ROOT/third_party/HLS_arbitrary_Precision_Types"
COMMIT=200a9ae
if [ ! -d "$D/.git" ]; then
  mkdir -p "$ROOT/third_party"
  git clone -q https://github.com/Xilinx/HLS_arbitrary_Precision_Types "$D"
fi
git -C "$D" checkout -q "$COMMIT" -- include 2>/dev/null || git -C "$D" checkout -q "$COMMIT"
for f in ap_int_special.h ap_fixed_special.h; do
  python3 - "$D/include/$f" <<'PY'
import sys
p = sys.argv[1]; s = open(p).read()
line = "template<typename _Tp> class complex;"
if line in s:
    s = "#include <complex>\n" + s.replace(line, "", 1); open(p, "w").write(s); print("patched", p)
PY
done
echo "AP_INT_INC=$D/include"
