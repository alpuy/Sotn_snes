# Diseño

## Reparto
- **SA-1**: código del juego en modo emulación 6502. La RAM de la NES es la I-RAM ($0000-$07FF).
- **S-CPU**: desde WRAM; sube gráficos en vblank, lee el mando, avisa al SA-1 y lleva el sonido.
- **MSU-1**: música grabada (`sotn-N.pcm`) y voces en BRR (`sotn.msu`).

## Código del juego
`tools/build.py` sigue el código desde las trazas (`data/`) y cambia cada acceso a $2000-$5FFF por `COP #firma`.
`cop_h` lo ejecuta contra una PPU, un mapper y un APU emulados. Cada banco SNES de 32K contiene una combinación
{B 16K, C 8K, E 8K} de la NES. Hay 127 huecos; las combinaciones de paso comparten el banco que tiene la mitad usada.
Los gráficos, ventanas y tablas van en los MB 5-8 ($C0-$FF, `$2220-$2223 = 4,5,6,7`). Más detalle en PORTING.md.

## Interrupciones
Los tres avisos de la S-CPU llegan por NMI: 1 vblank, 2 convertir imagen, 3 IRQ de línea. `INTRAP` aplaza un aviso
que llega con el motor trabajando. El manejador de vblank del juego no es reentrante: si uno tarda más de un
fotograma, se descarta el siguiente.

## Imagen
Modo 0, 224 líneas (líneas 8-231 de la NES). `convert.s` traduce nametables, sprites y paletas a colas en BW-RAM.

## Sonido
- Música: pistas 1 (menús), 2 (prólogo) y 3 (combate), elegidas por el banco del reproductor original.
- Efectos: registros 2A03 → 4 voces del DSP (envolvente, longitud y barrido en la S-CPU).
- Voces: BRR a 12 kHz por un anillo de 9 KB; bajan la música a 10/16 como el mapper.

## Límites
- Probado solo en snes9x y bsnes (núcleos libretro), no en consola.
- El código no visto en las trazas puede fallar. Las variables `MISSC/MISSB/MISSE` señalan un banco ausente.
- Efectos aproximados: ruido con las frecuencias del DSP, sin el modo corto; sin efectos DMC.
- Las canciones sin grabar suenan en silencio.
