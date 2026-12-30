# Guía para repetir el port con una versión nueva del juego

Notas de trabajo: qué se descubrió, qué depende de la versión y cómo rehacerlo. Versión actual: **v0.966** (CRC
`EDF6C782`; mapper 666, 8 MB PRG + 8 MB CHR); antes, v0.948 (`BFDE3134`) y v0.874. Las secciones sin otra indicación valen para todas. El reparto general está en [DESIGN.md](DESIGN.md).

## 1. Preparación
| Qué | Uso |
|---|---|
| ROM de NES | se pasa por `NES=`; nunca se sube al repositorio |
| `tools/s2.js` | script principal del emulador web oficial (el que contiene el mapper 666). Es la **referencia** de vídeo y sonido. Bájalo de la misma versión que la ROM; otra ruta: `S2=/ruta/s2.js` |
| cc65 (`ca65`, `ld65`) | `CC65=/ruta/bin/` |
| Node, Python 3 + numpy + Pillow, gcc | herramientas |
| snes9x (`af870e0`) y bsnes-libretro (`f9344df`) | se compilan como núcleos libretro. `tools/test/snes9x-brk-trace.patch` añade cuatro ayudas para el SA-1, abajo |
| Fuentes del mapper 666 (web oficial) | documentan los registros `$41xx` |
| Fuentes de sd2snes/FXPAK | para saber qué hace de verdad su núcleo SA-1 |

    gcc -O2 -I<libretro.h> -o cores/lr tools/test/lr.c -ldl
    export NES=juego.nes CC65=/ruta/bin/ CORES=/ruta/cores W=/ruta/trabajo
    tools/test/run.sh k 7000 260        # construye, juega sola y deja sheet.png

Ayudas del snes9x modificado (variables de entorno): `SA1TRACE=fichero` guarda las últimas 65536 instrucciones al ejecutar un BRK
o en el fotograma `SA1TRACEF`; `SA1WATCH=dir` avisa de cada escritura en una dirección de la I-RAM; `SA1PROF=a,b` mide dónde se
va el tiempo entre dos fotogramas (`tools/test/prof.py` lo resume). `LOGF` guarda contadores por fotograma (`log.py`).
Con bsnes no uses `LOGF`: ese núcleo no expone la memoria y el programa se cierra.

`lr` configura bsnes en su modo fiel: PPU y DSP exactos, sin HLE y con los conflictos de bus del SA-1.

## 2. Pasos con una versión nueva
1. Actualiza ROM y `s2.js`. Si la portada avisa de otra versión, comprueba que ambos coinciden.
2. **Repite las trazas** (`tools/trace.mjs`, sección 4). Las de `data/` son posiciones de la ROM: no sirven para otra versión.
3. Revisa cada punto de la sección 3. `build.py` se detiene con un `assert` si cambian los bancos fijos.
4. Extrae las capas de fondo de todas las salas: `python3 -I tools/laytab.py juego.nes data/tracelay.json`.
5. Compara el mapper de `s2.js` con el anterior (`diff`): la v0.948 añadió una unidad entera (`$4200`, sección 6c). `build.py` no avisa de eso.
6. Construye y ejecuta `run.sh`. Mira `MISSC` (banco de programa ausente), `gfx misses` y `dropped vblanks`.
7. Mira si el juego usa ahora alguna variable del motor (sección 3, I-RAM): fue el primer fallo de la v0.966.
8. Compara con la NES (sección 5) antes de publicar.
9. Regraba la música y extrae otra vez las voces (sección 3).

## 3. Lo que depende de la versión
**Bancos fijos ($E000).** El juego son **dos programas**: prólogo y castillo.

| | Banco fijo canónico | $C000 | Vectores $FFFA |
|---|---|---|---|
| Arranque | 3 | 2 | propios |
| Prólogo (Richter) | 63 (22 copias) | 2 | `8bf6 c2f6 16f8` |
| Castillo (Alucard) | 127 (64 copias) | **66** | `6df5 e0ff a1f6` |

En la v0.966 los vectores de los dos programas son `30f5 e0ff 61f6`.

Las copias solo cambian en `$E000-$EC41`, que son muestras de batería (DMC). Como la batería va en la pista MSU-1, basta una
copia de cada una (`EFAM`, `canon`). Eso redujo la ROM de 127 huecos a 54. Al ganar el prólogo el juego salta a `$FFED`
(`lda #$7f; sta $411e; jmp $f5b1`).

**Bancos de música (B ≥ $100).** Solo contienen un reproductor: `$8008` inicia y `$800B` avanza (A = canales ocupados por
efectos). Se sustituyen por un banco con `COP 'tick'`. El número de banco identifica la canción, y **su byte
bajo es el número de pista MSU-1**: `$10A` → `sotn-10.pcm`. Todos los bancos de canción empiezan por `MSTREAM1`; hay 203, pero
el juego solo pide unas 48. Se encuentran buscando las llamadas a la rutina que inicia una canción (`85 90 8d 79 02`; en v0.874
`$F82E` en el prólogo y `$F93A` en el castillo; en v0.948 `$F7BD` y `$F8FD`; en v0.966 `$F7B4` y `$F910`) y mirando qué carga en A:

| Origen | Canciones |
|---|---|
| Prólogo, constantes | `02 0A 16` |
| Castillo, constantes | `02 16 1C 24 25 26 27` |
| Castillo, tabla de salas: banco `$73`, `$BE08+X`, X desde 6 | `60`-`7C`, `23`-`27` |
| Banco `$FB`, tabla `$82B0` | `28 29 2B-31 72 74 77` |

`tools/songs.sh juego.nes rec` graba la lista (es una constante del script: revísala en cada versión). De una en una: `tools/song.mjs juego.nes 122 400 rec/22` toca una sin necesidad de llegar a ella jugando y encuentra el bucle
exacto comparando lo que escribe el reproductor en cada paso (exige un periodo entero y al menos 3600 pasos: con menos, un pasaje
repetido parece el bucle); `tools/pcm.py rec salida` crea las pistas. Usadas en las pruebas: `$10A` portada, `$102` prólogo,
`$116` combate, `$122` castillo, `$166` historia. La lista de la v0.966 es la misma. **El exterior del castillo no lleva música**: la NES tampoco pide
ninguna hasta la `$122`, ya dentro.

**Rutinas copiadas a RAM.** El juego copia a `$0700-$073F` sus rutinas de cambio de banco y cada programa tiene una versión
distinta. `build.py` busca `sta $4118` seguido de `jsr $072x` o de `pla; sta $a5` y lo parchea en la ROM de origen.

**I-RAM libre para el motor:** cambia en cada versión (la v0.948 obligó a mover variables). La lista vigente está en `src/vars.inc`. La v0.966 usa además `$07BD-$07BF`: `CTRL` pasó a `$07A6` y `E` a `$07F4`. Compruébala con
el campo `ramfree` de las trazas antes de mover nada en `src/vars.inc`.

**Direcciones usadas solo en las pruebas:** `$74` vida de Richter, `$05E1` vida del jefe.

## 4. Trazas: cómo se encuentra el código
    LOAD=a.st SAVE=b.st OUT=data node tools/trace.mjs juego.nes nombre ultimo_fotograma partida.pad [cada]
Anotan instrucciones ejecutadas, parejas de bancos, ventanas de `$6000`, bancos gráficos y canciones. `build.py` parte de
ellas y sigue saltos y ramas. Después `guess()` busca **rutinas que nunca se ejecutaron** con un criterio estricto y también las
convierte (en la prueba con código ocultado halló 3163 instrucciones reales y ninguna mal alineada). Los bancos de programa que
ninguna traza abrió se añaden a mano (`xtra`). Ese código está convertido **pero sin probar**: lo que `guess()` descarte seguirá
sin convertir y puede colgarse. Las trazas siguen siendo lo más fiable.

`data/missed.json` guarda los bancos que pidió alguna partida en SNES y faltaban: gráficos (`c4`) y ventanas de `$6000` (`win`), que salen de `miss.py`. `data/tracex*.json` son del explorador.

**Explorador automático:** `EXPLORE=900 SEED=1 OUT=dir node tools/trace.mjs juego.nes x1 2050 tools/test/pads/k.pad` juega la
partida grabada hasta el fotograma 2050 y después explora 900 segundos: guarda un estado en cada casilla nueva (sala + posición),
vuelve a las menos visitadas y prueba botones. Todo lo que ejecuta queda en la traza. Usa la posición de Alucard (`$48/$49`,
`$4B/$4C`) y su vida en la RAM FPGA (`$1A15`, que repone); **compruébalas en cada versión**.

Qué debe registrar la traza (aprendido con fallos):
- el banco de la ventana `$6000` en **cada** lectura, no una vez por fotograma (si no, faltan columnas del castillo);
- los bancos gráficos en cada escritura de `$4130-$4147` (si no, faltan enemigos);
- las instrucciones que tocan `$5000-$5FFF` y qué mitad (`$4115`) usan: con eso `build.py` las cambia por código nativo.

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
- `mapchk.py estado…` comprueba que la VRAM contiene lo que piden las nametables. Un error que dura más de unos fotogramas es real;
  si `TQR` ≠ `TQW` solo hay tiles en camino.
- `runs.py` agrupa las imágenes distintas y `pair.py` las pone junto a su referencia. `mk.py` da la línea de cada tarea de la CPU.
- Escrituras tardías en VRAM: con un `ppu.h` que avise al rechazarlas fuera del blanking, el resultado debe ser **cero**.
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

## 6b. Cómo se reparte el trabajo en cada fotograma
| Línea | CPU principal (código en WRAM) | SA-1 |
|---|---|---|
| 225 | `w_upload`: OAM, paleta, tablas HDMA, tiles, mapa, en ese orden. Espera hasta la 238 si la conversión está acabando | |
| ~240 | mensaje 1 | vblank del juego (NMI de NES) |
| ~38 | mensaje 3 | IRQ de línea del juego |
| ~42 | mensaje 4 y sonido, por canales | `convert1`: sprites y paleta, ya definitivos |
| 45-125 | entre canales pregunta (mensaje 5) si el juego ya espera al siguiente vblank | si espera, `convert`: mapa |
| 125 | mensaje 6: sigue ocupado, imagen sin cambios de mapa | |
| 100 | mensaje 2: el juego no espera nunca (la historia), se convierte ya | |

El mapa **no** se puede leer antes: el juego lo escribe durante la imagen, por delante del haz, y saldrían puertas o textos a medias.
La CPU principal usa entre 45 y 170 de las 262 líneas.

**Reglas que cuestan caro si se olvidan**
- Dentro de `convert` y de las trampas `INTRAP` vale 1. En modo E una interrupción no guarda el banco: `INTRAP` se pone **antes** de
  salir del banco del juego y solo se quita en código de la I-RAM (`EXSTUB`, `ENTSTUB`).
- Se entra en los manejadores del juego con la bandera I puesta (`sei`), como en la NES. Sin eso la IRQ de línea se anida.
- El mando devuelve unos después del octavo bit. Si no, el juego cree que es de SNES y lee dos veces: todo va al doble de velocidad.
- `$41C8` no debe devolver `$6D`: el juego subiría 16 KB de ondas en cada carga.
- La RAM de cartucho `$40:0000-3FFF` debe estar a cero la primera vez (marca `SOTN` en `$41:BFF8`).

**Subida de tiles.** El SA-1 copia cada tile a un anillo de 12 KB (`TQ`, `$41:C000`) formado por tramos `dirección VRAM, longitud,
datos`; los tiles seguidos en VRAM comparten tramo y la CPU principal los sube con un solo DMA. Con una lista de punteros, un DMA por
tile, cabían 40 tiles por vblank; la puerta del castillo necesita 49 y el puente 42. `MQ` (`$41:F000`) lleva el mapa: palabras
sueltas o filas de 32 (bit 15 de la dirección). Si toda la paleta es negra se apaga la pantalla y se sube durante todo el fotograma.

Antes de cada tramo y cada 4 entradas del mapa se mira la línea (`w_time`): si el vblank se acaba, el resto espera al siguiente.
Una escritura fuera del blanking se pierde **para siempre**, porque el SA-1 ya da ese tile por subido.

**Cargas.** Con la pantalla apagada o toda la paleta negra se manda el mensaje 6 (sin mapa): el SA-1 dedica el tiempo a la carga.
`BUSY` queda puesto para que nunca se vea un mapa a medio convertir.

**Lo que se convierte.** `ROWF` marca cada 32 bytes escritos: solo se miran esas filas. La capa dividida tiene su propia mitad de
VRAM (`$6000`) y su propia caché de tiles.

**Código nativo.** Los accesos más frecuentes a `$4Cxx` y `$5xxx` no pasan por COP: `build.py` crea subrutinas en `$E000-$EC41` del
banco fijo (muestras de batería que el port no usa).
Los demás usan una firma `COP` de un byte. Hay más parejas que firmas: las menos usadas llevan firma larga (252-255) y tabla en
`$F7:F000`. Para probar esos manejadores se fuerza a que el código normal los use (cambia el orden de `key=` en `build.py`). La rutina `$0700` del juego también salta a código propio (`fb63`, `fb127`).

## 6c. Las tres capas de fondo de la v0.948 (`$4200-$423F`)
El juego la detecta leyendo `$4C` en `$4200`. Está en `src/layers.s`.

| Registro | Uso |
|---|---|
| `$4200` | bit 7 activa; bits 0-2, modo estricto de cada capa; bit 3, solo el color 1 (sin usar) |
| `$4201/$4202` | primera línea y última + 1 de la franja |
| `$4204` | desplazamiento fino horizontal |
| `$4210+16·i` | capa i: bit 7 activa, bit 6 tabla por línea, ancho `16<<b0-2` y alto `16<<b3-5` en bloques; luego mapa, bloques y tiles (dirección / 256), desplazamiento X e Y |

La capa 2 va delante y la 0 detrás. En cada celda de 8 píxeles manda la paleta de la capa delantera que tenga píxeles; una capa de detrás con otra
paleta desaparece (estricta) o se pinta con la de delante (no estricta).

**En la SNES:** modo 0. BG1 = fondo de la NES, BG2 = capa 2, BG3 = capa 1, BG4 = capa 0. La barra de estado también usa BG2, con su mapa en `$7C00`;
cuatro canales HDMA cambian de una a otra en cada franja. Los tiles de las tres capas y de la barra comparten los huecos 1025-1919.
Cada capa guarda un mapa circular de 64x32 y solo se envían las columnas y filas nuevas, **cada una con un DMA**. Palabra por palabra (primera versión) el mapa
iba unas 150 celdas por detrás y salían arbustos desplazados.

La regla de la paleta se aplica solo entre la capa 0 y la 1, y por celdas enteras de 8x8: en los bordes entre capas algunos píxeles tienen otro color.
**Sin hacer:** tabla por línea (`$4210` bit 6: la usa una tabla del banco `$F4`, `$9D51`), modo del color 1 y la regla entre la capa 2 y las demás.

`tools/test/laychk.py juego.nes estado…` compara los mapas de la VRAM con la ROM. Unas celdas mal en la última columna solo están en camino.
`LAYERS=0` en `play.mjs` desactiva la unidad en la NES.

### Cambios para la v0.966
- El desplazamiento fino de las capas sale del X fino de la PPU, no de `$4204`.
- **Caché de tiles por rondas:** `LGEN` es la ronda actual y `LGOLD` la anterior, cuyos tiles se conservan hasta redibujarlo todo. `LROUND = 480` huecos por ronda.
  Una columna se vuelve a dibujar en cada imagen (`LSCRB`) para corregir restos.
- **Capa que vuelve:** se dibuja oculta y se enseña cuando la CPU principal ha pasado ese punto de la cola (`LWAIT`). Si no, se ven ladrillos de otra sala.
- **Bancos usados a la vez por las capas y por el fondo normal** (el 131, por ejemplo): cada uno necesita su formato, así que se guardan dos veces. `LMAP` (`$F7:B000`) da a las capas el número de la copia.
- **IRQ de línea que el programa aún no permite:** espera en `LINEP`. `WPEND` recuerda una ventana de `$6000` cuyo `$4106` está escrito y `$4116` no.
- La imagen de `WCODE` está en el último banco (`WIMG`, `$F7:C000`): ya no cabía en `CODE`.
- **Filas del mapa:** `MQ` guarda la dirección de la fila, no sus datos. `ROWP` marca las que ya esperan para no encolarlas otra vez, y `w_upload` une dos filas
  con una sin cambios en medio en un solo DMA. La cinta del relato reescribe unas 24 filas por fotograma: sin esto la cola crecía y las perforaciones salían cortadas.
- `build.py`: la decodificación estática no cruza instrucciones ejecutadas (`cut`). El juego parchea bytes en mitad de una instrucción.

## 6d. Salas dibujadas de forma nativa (rama `claude/video-nativo`)
En vez de seguir celda a celda lo que piden las tres capas, la sala entera se prepara en el PC y la CPU principal la copia de la ROM a la VRAM. Primera sala: el exterior
del castillo. El fondo de la NES (suelo y barra) y los sprites siguen por el camino general.

- `data/native.json`: salas -> 3 capas -> familias `[flags, mapa, bloques]` y sus tiles. Se obtienen con `node tools/test/layregs.mjs pad desde hasta`.
- `tools/native.py` genera tiles sin repetir y mapas de 64x32 (85 KB, encima de los bancos gráficos; `NATK` en `build.py`) y un directorio en `$F7:D400`.
  Tres clases de familia: fija (cielo, árboles), varios juegos de tiles con el mismo mapa (la puerta, 28 dibujos) y páginas de un mapa alto (el lobo, 16 posturas; la elige
  el desplazamiento vertical).
- `src/native.s` (SA-1): si **todas** las capas activas están en el directorio, publica en `NWANT` qué debe haber en la VRAM y el desplazamiento. Si falta una, vuelve al
  sistema general. Al entrar, la capa dividida deja libres los huecos de la sala (`NLIM`) y se espera a que la cola se vacíe.
- `w_native` (CPU principal): compara `NWANT` con lo que ya hay y copia lo que falta. No hay colas: si una imagen se pierde, la siguiente lo arregla.
- **Regla de la paleta:** los huecos de un árbol sobre el cielo tienen que ser negros (`"mask"`). Se pintan con el color que ese tile no usa, y las paletas 4-7 de BG3 son copias
  con ese color en negro. Quedan 14 celdas con los tres colores y hueco. Si la capa de detrás tiene la misma paleta, sí se ve por el hueco.
- Límites: mapas de 64x32 celdas como mucho, y los tiles de las tres capas y la barra comparten 895 huecos (aquí 659 y 236).
- `NONATIVE=1` al construir desactiva todo.

**Errores que salieron**
- El lobo sigue dentro del castillo, en una sala que no es nativa: sus bancos deben seguir en la ROM también en el formato general, o sale una trama de puntos.
- Al cambiar de dibujo no se oculta la capa hasta que lleguen los datos: la puerta parpadeaba.
- Suelo con el desplazamiento de la barra durante un fotograma (**también en las versiones sin salas nativas**): el manejador del juego llegaba después de la línea 100 y nadie
  mandaba ya la IRQ de línea. `w_poll` la manda hasta la línea 150, y si aun así falta se conserva el desplazamiento anterior una vez (`LATESC`).

- Sprites rotos solo en la versión `DEBUG`: el anillo de `mark` (`$41:B500`) pisaba `SOWN` (`$41:B800`). Ahora tiene 128 entradas.

**Medido** (`k`, 4200 fotogramas, snes9x imitando al FXPAK): 8 vblanks perdidos. En los primeros 3700, la versión sin salas nativas perdía 26. En la escena quieta del exterior
todas las imágenes son idénticas a la NES, en snes9x y en bsnes.

## 7. Mapa de la ROM (8 MB)
- `$2220-$2223 = 4,5,6,7`: los bancos 00-3F/80-BF siguen siendo los MB 1-4 (programa); C0-FF son los MB 5-8.
- Desde `$C0:0000`: bancos gráficos de 4 KB hacia arriba y ventanas de 8 KB hacia abajo.
- `$F7:0000`: SPC y tablas (`CPOS`, `PAIRTAB`, `ETAB`, `WINMAP`); ver `src/vars.inc`.
- **Los bancos no están donde en la NES.** El programa ocupa 71 huecos de 127 sin copias repetidas. Los gráficos van en los MB 5-8 y
  en los huecos de programa libres. `CPOS` da el banco SNES y el byte alto de la dirección de cada banco gráfico (0 = ausente).
- **Límite:** el SA-1 no admite más de 8 MB. Entran 1108 bancos gráficos distintos que cubren 1697: los 313 vistos en las trazas y
  luego los más cercanos a ellos. Si falta uno, el fondo o el sprite sale mal: `gfx misses` lo cuenta en las builds de prueba.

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
| Cuadros sueltos con el fondo movido 32 píxeles | la IRQ de línea entraba dos veces, anidada (faltaba `sei`) |
| Cuelgue raro tras un cambio de ritmo | NMI justo al entrar en un manejador, con `INTRAP` ya a 0 |
| Sprites con letras de otra pantalla | la cola de tiles no daba abasto |
| Reloj del menú a 97:00:09 | RAM de cartucho sin poner a cero |
| Tiles que se quedan de otra escena | la subida seguía fuera del vblank y esas escrituras se perdían |
| Una imagen suelta con el desplazamiento de otra | las tablas HDMA se preparaban al final, tarde |
| El castillo se congela a los pocos minutos | el emulador entrega dos veces el mismo NMI al escribir `$220B`; se ignora si `NMIACK` = 0 |
| Fallos raros solo en código poco usado | manejador de firma larga ensamblado con el ancho de A equivocado (`.a8`/`.a16`) |
| Columna gris en el combate con Drácula | **no es un error**: la NES la dibuja igual |
| Texto de la historia bien, retratos y luna sin dibujar | la rutina está en un banco al que solo se llega con `LDA #banco; JSR $0700; JMP (zp)`: `farcalls()` sigue esas llamadas |
| Cuelgue al convertir accesos por puntero no vistos | eran datos tomados por código. El código no visto solo puede usar instrucciones que alguna traza haya ejecutado (`used`) |
| Luna con tiles repetidos, según la partida | la NMI de la historia usa los punteros `$89-$93` del programa. Mientras `$05AA` no es 0 se guardan y se devuelven (`ZPSAVE`, `nmi_out`) |
| Parada en el rótulo CASTLEVANIA | el juego espera a que la canción llegue a `$0277 >= $18`. Sin el reproductor hay que contarlo: 256 pasos por posición (`SONGPOS`). También lo mira la canción `$25`, que en `$0B` pasa a la `$27`. `song.mjs` guarda las posiciones en `pos` |
| ROM que no arranca tras mover variables | `$07F4-$07F7` están en uso; de `$07A6-$07FF` busca cada dirección en `src/` antes de usarla |
| **Pantalla negra en el FXPAK Pro**, bien en los emuladores | en modo emulación su núcleo SA-1 lee el vector de COP en `$FFFC` (reset) y no en `$FFF4` (`sa1.v`, `exe_mmc_addr_r <= {16'h00FF,...}`). El vector de reset apunta a `entry` (`$E695`): si ve los stubs en `$075B` es el SA-1 y salta a `cop_h`; si no, es el arranque. Ninguna instrucción puede empezar en `$E695` de un banco de programa: `build.py` deja ese byte libre |
| Cuelgue en la pelea con Drácula, distinto cada vez | la primera versión de esa entrada estaba en `$E100`, donde `build.py` pone rutinas propias. Si un mensaje llegaba al SA-1 justo ahí, `sa1_nmi` lo tomaba por la entrada y el programa saltaba a basura |
| La imagen se para al empezar cada voz (solo en el FXPAK) | cada búsqueda en el `.msu` lee 16 KB de la tarjeta y el código la esperaba dos veces por voz. Ahora la tabla se lee una vez al arrancar (`W_VTAB`) y la espera no para nada (`W_VON = 2`). Una pista tampoco se pide mientras se abre la anterior |
| Mensajes perdidos al arrancar | el SA-1 borraba con `$220B` un mensaje enviado antes de tiempo y todo se paraba. `NMIACK` vale 1 hasta que `sa1_reset` termina |
| Pantalla azul tras un relámpago (v0.948) | la NMI entraba entre dos escrituras de `$2006` y el alternador quedaba al revés. Se guarda y se devuelve (`WTOG`, `TREG+1`) |
| Texto de la barra ausente al arrancar | `LGEN` = 0 hacía pasar por ocupados todos los huecos de tiles; empieza en 1 |

| Cuelgue o imagen parada al azar, al estrenar un banco gráfico | `getidx` devuelve el índice en A de 8 bits y el byte alto es basura; `tax` lo copia entero y `sta IUSE,x` escribía `FRAMEC` hasta 64 KB más allá, por ejemplo en la longitud de un tramo de `TQ`. Se limpia con `xba; lda #0; xba`. **El fallo estaba en todas las versiones anteriores** |
| Menú que salta un fotograma (v0.966) | `WTAG` se solapaba con `XFINE` |
| Salto a `$F1D0` | byte parcheado en mitad de una instrucción, alcanzado desde copias viejas de un banco (`cut`) |
| Letras que faltan en la barra | `alloc2` no usaba los huecos hasta `LEND` |

**Encontrar quién pisa un dato:** guarda el estado en varios fotogramas, recorre el anillo `TQ` hasta el primer tramo imposible y vigila ese byte con `SA1WATCH`.
Si no aparece nadie, compara el valor con los contadores (`FRAMEC`): así se halló el fallo del índice.
`win [248,327]` en `miss.py` es un paso intermedio entre dos escrituras y no importa.
| Negro al arrancar en el simulador del FXPAK (v0.966), bien en snes9x | `NMIACK` se ponía a 0 antes del `jml` al juego: un mensaje en ese hueco volvía al banco 0. Ahora el arranque sale por `EXSTUB`, como cualquier trampa. **Pasa siempre el simulador (30 fotogramas) antes de publicar** |

## 8b. Simular el núcleo del FXPAK
`tools/fxpak/build.sh FUENTES_SD2SNES SALIDA` compila el Verilog real de su SA-1 con una CPU principal simulada. Uso: `SALIDA/tb sotn.sfc 24 gen/labels.txt`
(unos 3 s por fotograma). Guarda BW-RAM e I-RAM para compararlas con snes9x (`$41:0000`, 4 KB, y `$41:1800`, 4 KB): en la portada son idénticas.
La CPU simulada tiene que vaciar las colas (`TQR=TQW`, `MQR=MQW`, `FRDY=0`); si no, solo se convierte la primera imagen.
`tools/test/snes9x-fxpak.patch` hace que snes9x se comporte como el FXPAK en partidas largas: `FXCOP=1` (vector de COP en `$FFFC`) y `MSULAT=líneas` (tiempo de
búsqueda de la tarjeta). Recompila también `sa1cpu.cpp` (`touch`): incluye `cpuops.cpp`. Control: una ROM sin la entrada tiene que salir negra con `FXCOP=1`.
Prueba cada versión con varias semillas de `mash.py` y latencias distintas (300 a 1100): los fallos de sincronía solo salen así.

El simulador no incluye la CPU principal, el vídeo, el sonido, el MSU-1 ni los tiempos exactos de la memoria.

## 9. Estado y pendientes
v0.966, snes9x imitando al FXPAK (`FXCOP=1`), partidas seguidas de portada a castillo: `f1` (16500 fotogramas, `MSULAT=1100`) y `f2` (19500, `MSULAT=300`),
29 vblanks perdidos en cada una, ningún cuelgue y ningún banco gráfico ausente. `k` (4200 fotogramas): 2050 idénticos a la NES; el port de la v0.948 daba 2444.
Una misma ROM puede no fallar en una partida y sí en otra: ejecuta siempre `k`, `f1` y `f2`.
- [x] Portada, menús, prólogo, historia, puente, entrada y primeras salas del castillo
- [x] Intro y menús idénticos píxel a píxel salvo imágenes sueltas
- [ ] Cinta del relato: alguna perforación sale aún con un borde irregular durante unos fotogramas
- [ ] Puerta del castillo: el mapa va un fotograma por detrás de los sprites
- [ ] Las cargas duran más que en la NES (de 14 a 22 fotogramas la primera, de 8 a 13 las del castillo), así que la acción se desfasa respecto a la referencia
- [ ] Resto de zonas del castillo: convertidas por análisis, sin jugar
- [x] Final del combate con Drácula (dos formas), historia con retratos, luna, rótulo, bosque y castillo en una sola partida seguida
- [ ] Luz de Drácula: mueve más tiles de los que caben por fotograma; el mapa puede tardar unos 10 fotogramas en ponerse al día
- [ ] Prueba en un FXPAK Pro real
