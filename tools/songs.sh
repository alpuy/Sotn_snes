#!/bin/bash
# songs.sh game.nes recdir [jobs] : records every song that the game can ask for (docs/PORTING.md, section 3). Skips the ones done
cd "$(dirname "$0")"; nes=$1; rec=$2; mkdir -p "$rec"
L="02 0a 16 1c 22 $(printf '%02x ' {35..49}) $(printf '%02x ' {96..124})"
for s in $L; do [ -s "$rec/$s.json" ] || echo $s; done | xargs -P${3:-3} -I{} node song.mjs "$nes" 1{} 400 "$rec/{}"
