# SotN NES → SNES (SA-1 + MSU-1), prueba

Convierte tu propia ROM de *Castlevania: Symphony of the Night* para NES (port de Elrinth, mapper 666,
**v0.874 Enhanced**) en una ROM de SNES. El código 6502 original del juego se ejecuta tal cual en el SA-1;
solo se sustituyen los accesos al hardware de la NES. Aquí no hay datos del juego.

Alcance: aviso, título, nombre/partidas y prólogo completo, incluido el combate con Drácula.
El resto del juego no está convertido.

## Construir
Requisitos: Python 3, cc65 (`ca65`, `ld65`), gcc; para la música, Node, numpy y `s2.js`
(el script principal del emulador web oficial, junto a `tools/h.mjs`).

    CC65=/ruta/cc65/bin/ python3 tools/build.py juego.nes data out
    gcc -O2 -o voices tools/voices.c && ./voices juego.nes out/sotn.msu 0x300010
    for s in 0a 02 16 22 66; do node tools/song.mjs juego.nes 1$s 400 rec/$s; done
    python3 tools/pcm.py rec out
    python3 tools/bps.py juego.nes out/sotn.sfc out/sotn.bps      # opcional

`sotn.sfc`, `sotn.msu` y `sotn-*.pcm` deben estar en la misma carpeta y con el mismo nombre base.

Diseño y límites: [docs/DESIGN.md](docs/DESIGN.md). Repetir el port con otra versión: [docs/PORTING.md](docs/PORTING.md).
