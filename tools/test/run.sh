#!/bin/bash
# run.sh pad frames every : test build that plays tools/test/pads/<pad>.pad by itself, run in snes9x (and bsnes with B=1),
# with a contact sheet and the engine's counters.
# env: NES = NES ROM, CC65 = cc65 bin/ with the slash, CORES = folder with *_libretro.so and lr, W = work folder,
# MSU = folder with sotn.msu and sotn-*.pcm (without them the castle is not a fair test: every sword swing is a speech clip)
set -e -o pipefail
T=$(cd "$(dirname "$0")" && pwd); mkdir -p "$W/run"; cd "$W"
AUTOPLAY=$T/pads/$1.pad ASFLAGS="-DDEBUG -DAUTOPLAY" python3 $T/../build.py "$NES" $T/../../data rom_$1 | tail -4
[ -z "$MSU" ] || ln -sf $MSU/sotn.msu $MSU/sotn-*.pcm rom_$1/
rm -f run/S_*.ppm run/B_*.ppm
LOGF=$LOG RAWOUT=$RS timeout 100 $CORES/lr $CORES/snes9x_libretro.so rom_$1/sotn.sfc $2 none.txt run/S $3 > run/S.log 2>&1 &
[ -z "$B" ] || RAWOUT=$RB timeout 110 $CORES/lr $CORES/bsnes_libretro.so rom_$1/sotn.sfc $2 none.txt run/B $3 > run/B.log 2>&1 &
wait
python3 -I $T/sheet.py 'run/S_*.ppm' sheet.png 9
python3 -I $T/ram.py run/S.state | head -1; python3 $T/miss.py run/S
