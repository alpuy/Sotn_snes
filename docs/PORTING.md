# Guía para repetir el port con una versión nueva del juego

Notas de trabajo: qué se descubrió, qué depende de la versión y cómo rehacerlo. Versión de referencia: **v0.874 Enhanced**
(mapper 666, 8 MB PRG + 8 MB CHR). El reparto general está en [DESIGN.md](DESIGN.md).

## 1. Preparación
| Qué | Uso |
|---|---|
| ROM de NES | se pasa por `NES=`; nunca se sube al repositorio |
| `tools/s2.js` | script principal del emulador web oficial (el que contiene el mapper 666). Es la **referencia** de vídeo y sonido. Bájalo de la misma versión que la ROM |
| cc65 (`ca65`, `ld65`) | `CC65=/ruta/bin/` |
| Node, Python 3 + numpy + Pillow, gcc | herramientas |
| snes9x (`af870e0`) y bsnes-libretro (`f9344df`) | se compilan como núcleos libretro. `tools/test/snes9x-brk-trace.patch` guarda las últimas 4096 instrucciones del SA-1 al ejecutar un BRK (`SA1TRACE=fichero`) |
| Fuentes del mapper 666 (web oficial) | documentan los registros `$41xx` |
| Fuentes de sd2snes/FXPAK | para saber qué hace de verdad su núcleo SA-1 |

    gcc -O2 -I<libretro.h> -o cores/lr tools/test/lr.c -ldl
    export NES=juego.nes CC65=/ruta/bin/ CORES=/ruta/cores W=/ruta/trabajo
    tools/test/run.sh k 7000 260        # construye, juega sola y deja sheet.png

`lr` configura bsnes en su modo fiel: PPU y DSP exactos, sin HLE y con los conflictos de bus del SA-1.

## 2. Pasos con una versión nueva
1. Actualiza ROM y `s2.js`. Si la portada avisa de otra versión, comprueba que ambos coinciden.
2. **Repite las trazas** (`tools/trace.mjs`, sección 4). Las de `data/` son posiciones de la ROM: no sirven para otra versión.
3. Revisa cada punto de la sección 3. `build.py` se detiene con un `assert` si cambian los bancos fijos.
4. Construye y ejecuta `run.sh`. Mira `MISSC` (banco de programa ausente), `gfx misses` y `dropped vblanks`.
5. Compara con la NES (sección 5) antes de publicar.
6. Regraba la música nueva y añade las canciones a `src/sound.inc` y a las herramientas de música.

## 3. Lo que depende de la versión
**Bancos fijos ($E000).** El juego son **dos programas**: prólogo y castillo.

| | Banco fijo canónico | $C000 | Vectores $FFFA |
|---|---|---|---|
| Arranque | 3 | 2 | propios |
| Prólogo (Richter) | 63 (22 copias) | 2 | `8bf6 c2f6 16f8` |
| Castillo (Alucard) | 127 (64 copias) | **66** | `6df5 e0ff a1f6` |

Las copias solo cambian en `$E000-$EC41`, que son muestras de batería (DMC). Como la batería va en la pista MSU-1, basta una
copia de cada una (`EFAM`, `canon`). Eso redujo la ROM de 127 huecos a 54. Al ganar el prólogo el juego salta a `$FFED`
(`lda #$7f; sta $411e; jmp $f5b1`).

**Bancos de música (B ≥ $100).** Solo contienen un reproductor: `$8008` inicia y `$800B` avanza (A = canales ocupados por
efectos). Se sustituyen por un banco con `COP 'tick'`. El número de banco identifica la canción: `$116` combate; `$102`,
`$10A`, `$122` y `$166` aparecen en historia y castillo.

**Rutinas copiadas a RAM.** El juego copia a `$0700-$073F` sus rutinas de cambio de banco y cada programa tiene una versión
distinta. `build.py` busca `sta $4118` seguido de `jsr $072x` o de `pla; sta $a5` y lo parchea en la ROM de origen.

**I-RAM libre para el motor:** solo `$0746-$077F` y `$07A6-$07FF`. El control de Alucard usa `$0780-$07A5`. Compruébalo con
el campo `ramfree` de las trazas antes de mover nada en `src/vars.inc`.

**Direcciones usadas solo en las pruebas:** `$74` vida de Richter, `$05E1` vida del jefe.

## 4. Trazas: cómo se encuentra el código
    LOAD=a.st SAVE=b.st OUT=data node tools/trace.mjs juego.nes nombre ultimo_fotograma partida.pad [cada]
Anotan instrucciones ejecutadas, parejas de bancos, ventanas de `$6000`, bancos gráficos y canciones. `build.py` parte de
ellas y sigue saltos y ramas. Lo que nunca se ejecutó ni se alcanza **no está convertido y puede colgarse**: hay que
recorrer cada zona, menú, enemigo y muerte.

Los `.pad` tienen una palabra por lectura del mando: byte alto = botones (A B Sel Start ↑ ↓ ← →), byte bajo = trucos de prueba.

| Bit | Truco |
|---|---|
| 1 | vida de Richter a 50 |
| 2 | vida del jefe a 1 |
| 4 | sin Start en el prólogo |
| 8 | salto directo al castillo (solo builds de prueba y `play.mjs`) |

## 5. Comparar con la NES
    node tools/test/ref.mjs 4000 ref.rgb tools/test/pads/k.pad
    RS=snes.rgb tools/test/run.sh k 4000 500
    REF=ref.rgb python3 tools/test/cmp.py $W/snes.rgb
- Se comparan 224 líneas (NES 8-231) con los colores ya reducidos a los 15 bits de la SNES.
- Las cargas duran distinto en cada consola, así que la acción se desfasa. Hay que alinear por escena, no por número de fotograma.
- `irq.mjs` lista en qué línea escribe el juego cada registro; `nesreg.mjs` y `tm.py` muestran el mismo estado en NES y SNES.
- `d6502.py` desensambla un banco de 8 KB.

## 6. Mapper 666: qué se emula
| Registro | Estado |
|---|---|
| `$4108/$4118`, `$410E/$411E` | bancos B y E: `bankset` |
| `$4106/$4116` | ventana `$6000`: `winset` copia el banco por DMA del SA-1 |
| `$4110-$4114` | puerto con autoincremento a la RAM FPGA; el castillo dibuja con él |
| `$4115` | mitad de la RAM FPGA visible en `$5000` |
| `$4120-$4121`, `$4126-$412F` | modo, atributos por tile, nametables |
| `$4130-$4147` | bancos gráficos |
| `$4150-$4153` | IRQ de línea |
| `$4170-$4173` | capa dividida, cualquier franja vertical |
| `$4176-$4178` | modo de color, solo sprites y un modo a la vez |
| `$4180/$4181`, `$41FE` | música y voces |
| `$4122`, volteos de `$4121`, `$4174/$4175`, desplazamiento X e Y de la capa, anchura de la franja | **no**: no se ha visto que el juego los necesite |

## 7. Mapa de la ROM (8 MB)
- `$2220-$2223 = 4,5,6,7`: los bancos 00-3F/80-BF siguen siendo los MB 1-4 (programa); C0-FF son los MB 5-8.
- Desde `$C0:0000`: bancos gráficos de 4 KB hacia arriba y ventanas de 8 KB hacia abajo.
- `$F7:0000`: SPC y tablas (`CPOS`, `PAIRTAB`, `ETAB`, `WINMAP`); ver `src/vars.inc`.
- **Límite:** el SA-1 no admite más de 8 MB, y el juego ocupa 16 MB más las voces. No todo cabe a la vez.

## 8. Errores ya encontrados
| Síntoma | Causa |
|---|---|
| Cuelgue al empezar el castillo | se buscaba la rutina de RAM con una única dirección interna |
| BRK en `$C069` | se suponía `$C000` = banco 2 en todo el juego |
| Pantalla sin fondo o corrupta | faltaba `$4110-$4115` |
| Bosque negro | la capa dividida estaba en las líneas 200-239 y se suponía arriba |
| Imagen desplazada en vertical en fotogramas alternos | la tabla HDMA compartía memoria con el sonido |
| IRQ repetida | el castillo programa dos por imagen (31 y 238); hay que respetar `$4150` |
| Letras sobre el paisaje | se desbordaba la cola de tiles |
| Cuelgue al pausar | código que no estaba en las trazas |
| Columna gris en el combate con Drácula | **no es un error**: la NES la dibuja igual |

## 9. Estado y pendientes
- [x] Portada, menús, prólogo, final del prólogo
- [x] Bosque, puente, entrada del castillo, menú de estado (primera pasada en snes9x)
- [ ] Comparación píxel a píxel del castillo
- [ ] Fotogramas perdidos en el castillo
- [ ] Canciones `$102`, `$10A`, `$122`, `$166`
- [ ] Resto de zonas del castillo
- [ ] Prueba en un FXPAK Pro real
