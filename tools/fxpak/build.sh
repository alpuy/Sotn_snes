#!/bin/sh
# build.sh SD2SNES OUT : simulator of the SA-1 core of the FXPAK Pro (needs: pip install yowasp-yosys, clang++)
# then, in an empty directory:  OUT/tb sotn.sfc FRAMES gen/labels.txt [frame to press Start]
# It writes bw.bin (BW-RAM) and ir.bin (I-RAM). About 3 s for each frame.
set -e
H=$(cd "$(dirname "$0")" && pwd); C="$1/verilog/sd2snes_sa1"; mkdir -p "$2"; cp "$C/sa1.v" "$H/ip.v" "$H/tb.cc" "$2"
python3 -I - "$C/dec_table.mif" "$2/dec.hex" <<'P'
import sys,re
r=[0]*256
for m in re.finditer(r'^\s*([0-9A-Fa-f]+)\s*:\s*([01]{32})',open(sys.argv[1]).read(),re.M):r[int(m[1],16)]=int(m[2],2)
open(sys.argv[2],'w').write('\n'.join('%08x'%x for x in r))
P
cd "$2"
yowasp-yosys -q -p "read_verilog -sv -DMK3 ip.v sa1.v; hierarchy -top sa1; proc; flatten; opt -full; clean -purge; write_cxxrtl -g0 -O6 sa1.cc"
clang++ -O3 -march=native -std=c++17 -I "$(python3 -c 'import yowasp_yosys,os;print(os.path.dirname(yowasp_yosys.__file__))')/share/include/backends/cxxrtl/runtime" -o tb tb.cc
