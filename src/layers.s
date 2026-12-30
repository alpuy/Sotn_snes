; The unit of three background layers, $4200-$423F (mapper of v0.948). Between two lines it shows three maps of 16x16 blocks,
; each with its own scroll, in place of the background. Here they are BG2 (layer 2, the front one), BG3 and BG4.
; Everything is in the graphics ROM: map (1 byte per block) -> block (4 words: tile, palette, flips) -> tiles, already
; in the format of the SNES (build.py stores those banks as they are).
; $4200: bit 7 on. $4201/$4202: lines. Layer n at $4210+16n: flags (7 on, 0-2 width, 3-5 height, 16 << x blocks),
; map, blocks, tiles (address / 256, 16 bits each), scroll X, scroll Y.
; Not done: the per-line scroll (flag 6), writes to the graphics ($4208), and one palette for each 8 pixels: the NES drops or
; recolours the pixels of a layer that shares 8x1 pixels with another palette in front. Here every layer keeps its colours.
; DBR=$41, D=$0700, A8 X16. Each layer remembers which cells of the world its map holds and draws only what is new.
LI      = $00            ; layer * 2
LR      = $02            ; its registers: 16 * layer
MP      = $04            ; long pointers to the 4K bank of the map and of the blocks
BP      = $08
MPB     = $0c            ; which bank they hold
BPB     = $0e
TB      = $10            ; the last 4K bank of tiles, LKH = its key
LKH     = $14
LS      = $1a            ; world column of the cell
LN      = $1c            ; world row
LNR     = $1e            ; offset of the map row
LBX     = $20            ; -> LROW
LC0     = $22            ; what the picture needs: columns, rows (end not included)
LC1     = $24
LR0     = $26
LR1     = $28
LCM     = $2a            ; width - 1, height - 1, log2 of the width
LHM     = $2c
LUB     = $2e            ; tiles: first 4K bank, first tile in it
LUT     = $30
LSH     = $32
LATT    = $36
LPRI    = $38
LT      = $3e            ; (KEY, T0, T1, WANT and VICT belong to the tile cache)

layers:
  .a8
  .i16
  lda a:.loword(REG42)
  bmi :+
  stz a:NBAN
  lda a:.loword(LOON)
  beq *+5
  jsr l_off
  stz a:.loword(LOON)
  rts
: A16
  lda #$ffff
  sta a:TQNV
  sta z:MPB
  sta z:BPB
  sta z:TB
  stz z:MP
  stz z:BP
  lda #16
  sta a:TQK
  stz a:LOACC
  lda a:LNEXT
  bne :+
  lda #LSTART
  sta a:LNEXT
  A8
  jsr l_round
  A16
: A8
  lda a:.loword(REG42)+1     ; the lines of the picture: 8-231
  cmp #8
  bcs :+
  lda #8
: sta a:.loword(LOY0)
  lda a:.loword(REG42)+2
  cmp #232
  bcc :+
  lda #232
: sta a:.loword(LOY1)
  cmp a:.loword(LOY0)
  beq @none
  bcs :+
@none:
  lda a:.loword(LOON)
  beq *+5
  jsr l_off
  stz a:.loword(LOON)
  rts
: A16
  jsr n_layers
  bcc :+
  jmp @end
: ldx #4
@layer:
  stx z:LI
  txa
  asl
  asl
  asl
  sta z:LR
  tax
  lda a:.loword(REG42)+$10,x
  bit #$80
  beq @next
  jsr l_same
  jsr l_need
  jsr l_front
  jsr l_draw
  jsr l_hide
  ldx z:LI
  lda a:LVAL,x
  cmp #1
  beq @next
  lda a:LWAIT,x
  beq @show
  dec a             ; between TQR and TQW in the ring?
  sta z:T0
  lda z:<TQR
  cmp z:T0
  lda #0
  rol
  sta z:T1          ; 1: TQR >= T0
  lda z:<TQW
  cmp z:T0
  lda #0
  rol               ; 1: TQW >= T0
  eor #1
  clc
  adc z:T1          ; behind both ends of a straight queue: 1 of 2
  tay
  lda z:<TQW
  cmp z:<TQR
  tya
  bcs :+
  dec a             ; wrapped: one of the two is enough
: cmp #1
  bcc @next         ; its cells have not arrived
@shown:
  stz a:LWAIT,x
@show:
  lda f:l_bit,x
  tsb a:LOACC
@next:
  .a16
  ldx z:LI
  dex
  dex
  bpl @layer
  lda a:LWRAP       ; the tile cache has started again: draw all, so that it knows which tiles are in use
  beq @old
  stz a:LWRAP
  ldx #4
@w:
  ldy a:LVAL,x
  cpy #2
  bcc :+
  lda #3
  sta a:LVAL,x
  bra :++
: stz a:LVAL,x
: dex
  dex
  bpl @w
  bra @end
@old:               ; every layer drawn since the round began: the tiles of the last one may go
  ldx #4
: lda a:LVAL,x
  cmp #3
  bcs @end
  dex
  dex
  bpl :-
  A8
  lda a:LGEN
  sta a:LGOLD
  A16
@end:
  A8
  lda a:LOACC
  sta a:.loword(LOON)
  rts
l_off:              ; the layers are hidden: their tiles may go
  .a8
  jsr l_round
  A16
  stz a:LVAL
  stz a:LVAL+2
  stz a:LVAL+4
  stz a:LWAIT
  stz a:LWAIT+2
  stz a:LWAIT+4
  A8
  rts
l_round:            ; a new round of the tile cache: 1-255
  .a8
  inc a:LGEN
  bne :+
  inc a:LGEN
  phx               ; the old marks could be taken for new ones
  ldx #LEND/2-1025
@z: stz a:LSTAMP,x
  dex
  bpl @z
  plx
: lda a:LGEN        ; no older tiles to keep
  sta a:LGOLD
  stz a:LCNT
  stz a:LCNT+1
  rts
l_bit:  .word 8,4,2      ; bit of $212C: layer 0 = BG4, 1 = BG3, 2 = BG2
l_base: .word $3800,$3000,$2800
l_pri:  .word $2000,$2000,0

; the same world as before? Only other tiles (an animation): draw again, without a black screen
l_same:
  .a16
  ldx z:LR
  lda a:.loword(REG42)+$10,x
  and #$3f
  cmp a:LKEYS+8,x
  bne @hard
  lda a:.loword(REG42)+$11,x
  cmp a:LKEYS+1,x
  bne @hard
  lda a:.loword(REG42)+$13,x
  cmp a:LKEYS+3,x
  bne @hard
  lda a:.loword(REG42)+$15,x
  cmp a:LKEYS+5,x
  beq @ok
  sta a:LKEYS+5,x
  ldx z:LI
  lda a:LVAL,x
  cmp #2
  bcc @h0
  lda #3
  sta a:LVAL,x
  bra @ok
@hard:
  lda a:.loword(REG42)+$10,x
  and #$3f
  sta a:LKEYS+8,x
  lda a:.loword(REG42)+$11,x
  sta a:LKEYS+1,x
  lda a:.loword(REG42)+$13,x
  sta a:LKEYS+3,x
  lda a:.loword(REG42)+$15,x
  sta a:LKEYS+5,x
  ldx z:LI
@h0:
  stz a:LVAL,x
@ok:                ; what the cells need to know of the layer
  ldx z:LR
  lda a:LKEYS+8,x
  pha
  and #7
  clc
  adc #4
  sta z:LSH
  tay
  jsr l_mask
  sta z:LCM
  pla
  lsr
  lsr
  lsr
  clc
  adc #4
  tay
  jsr l_mask
  sta z:LHM
  lda a:LKEYS+1,x
  sta a:LFP
  lda a:LKEYS+3,x
  sta a:LOP
  lda a:LKEYS+5,x
  pha
  lsr
  lsr
  lsr
  lsr
  sta z:LUB
  pla
  and #15
  asl
  asl
  asl
  asl
  sta z:LUT
  ldx z:LI
  lda f:l_pri,x
  sta z:LPRI
  lda #$ffff        ; (the pointers belong to the layer)
  sta z:MPB
  sta z:BPB
  rts
l_mask:             ; A = 2^Y - 1
  lda #0
: sec
  rol
  dey
  bne :-
  rts

l_need:             ; scroll -> LC0, LC1, LR0, LR1 and what the S-CPU has to write
  .a16
  ldx z:LR
  ldy z:LI
  lda a:.loword(REG42)+$17,x
  sta a:.loword(LOH),y
  lsr
  lsr
  lsr
  sta z:LC0
  clc
  adc #33
  and #$1fff
  sta z:LC1
  lda a:.loword(LOY0)
  and #$ff
  clc
  adc a:.loword(REG42)+$19,x
  lsr
  lsr
  lsr
  sta z:LR0
  lda a:.loword(LOY1)
  and #$ff
  dec a
  clc
  adc a:.loword(REG42)+$19,x
  lsr
  lsr
  lsr
  inc a
  and #$1fff
  sta z:LR1
  lda a:.loword(REG42)+$19,x
  clc
  adc #7
  sta a:.loword(LOV),y
  rts

l_s13:                ; difference of two columns or rows (they have 13 bits)
  .a16
  and #$1fff
  cmp #$1000
  bcc :+
  ora #$e000
: cmp #0
  rts

l_draw:
  .a16
  ldx z:LI
  lda a:LVAL,x
  bne *+5
  jmp @init
  cmp #3
  bne *+5
  jmp @init
  lda z:LC0         ; far from what the map holds?
  sec
  sbc a:LX0,x
  jsr l_s13
  bmi :+
  cmp #33
  bcs @far
  bra :++
: cmp #.loword(-32)
  bcc @far
: lda z:LR0
  sec
  sbc a:LY0,x
  jsr l_s13
  bmi :+
  cmp #28
  bcs @far
  bra :++
: cmp #.loword(-28)
  bcc @far
:                   ; forget what is outside now: the map is a ring
  lda z:LC0
  sec
  sbc a:LX0,x
  jsr l_s13
  bmi :+
  lda z:LC0
  sta a:LX0,x
: lda z:LC1
  sec
  sbc a:LX1,x
  jsr l_s13
  bpl :+
  lda z:LC1
  sta a:LX1,x
: lda z:LR0
  sec
  sbc a:LY0,x
  jsr l_s13
  bmi :+
  lda z:LR0
  sta a:LY0,x
: lda z:LR1
  sec
  sbc a:LY1,x
  jsr l_s13
  bpl :+
  lda z:LR1
  sta a:LY1,x
: lda a:LY1,x
  sec
  sbc a:LY0,x
  jsr l_s13
  beq @far
  bpl @cols
@far:
  lda a:LVAL,x
  cmp #2
  bcc @init
  lda #3
  sta a:LVAL,x
@init:
  inc a:LVAL,x
  lda z:LC0
  sta a:LX0,x
  lda z:LC1
  sta a:LX1,x
  lda z:LR0
  sta a:LY0,x
  sta a:LY1,x
  cpx #2
  bne @cols
  jsr l_fclear
  ldx z:LI
@cols:
  .a16
  lda #$8000
  sta a:LVERT
  lda a:LX1,x
  cmp z:LC1
  beq @left
  jsr l_croom
  bcs *+5
  jmp @stop
  lda a:LX1,x
  jsr l_col
  ldx #1
  jsr l_note
  ldx z:LI
  lda a:LX1,x
  inc a
  and #$1fff
  sta a:LX1,x
  bra @cols
@left:
  lda a:LX0,x
  cmp z:LC0
  beq @rows
  jsr l_croom
  bcc @stop
  lda a:LX0,x
  dec a
  and #$1fff
  jsr l_col
  ldx #.loword(-1)
  jsr l_note
  ldx z:LI
  lda a:LX0,x
  dec a
  and #$1fff
  sta a:LX0,x
  bra @left
@rows:
  stz a:LVERT
  lda a:LY1,x
  cmp z:LR1
  beq @up
  jsr l_rroom
  bcc @stop
  lda a:LY1,x
  jsr l_row
  ldx z:LI
  lda a:LY1,x
  inc a
  and #$1fff
  sta a:LY1,x
  bra @rows
@up:
  lda a:LY0,x
  cmp z:LR0
  beq @done
  jsr l_rroom
  bcc @stop
  lda a:LY0,x
  dec a
  and #$1fff
  jsr l_row
  ldx z:LI
  lda a:LY0,x
  dec a
  and #$1fff
  sta a:LY0,x
  bra @up
@done:
  lda a:LVAL,x
  cmp #1
  bne :+
  lda z:<TQW
  ora #1
  sta a:LWAIT,x
: lda #2
  sta a:LVAL,x
  rts
@stop:              ; the queues are full: go on with the next picture. A new place stays black until it is complete
  .a16
  lda a:LVAL,x
  cmp #1
  bne :+
  A8
  lda #1
  sta z:<BUSY
  A16
: rts

l_croom:            ; carry clear: no room for a column
  .a16
  phx
  jsr tqfree
  plx
  cmp #760
  rts
l_mroom:            ; for cells of layer 0 that change
  .a16
  lda z:<MQW
  sec
  sbc z:<MQR
  and #MQMASK
  cmp #$0e00
  bcs :+
  jsr tqfree
  cmp #760
  rts
: clc
  rts
l_rroom:            ; the same for a row
  .a16
  phx
  jsr tqfree
  plx
  cmp #960
  rts

l_rofs:             ; LN -> LNR
  .a16
  lda z:LN
  lsr
  and z:LHM
  ldy z:LSH
: asl
  dey
  bne :-
  sta z:LNR
  rts

l_row:              ; A = row
  .a16
  sta z:LN
  ldx z:LI
  beq @own
  cpx #2
  bne :+
  sec               ; layer 0 behind this row
  sbc a:LFKY
  and #31
  asl
  tax
  lda #LKFORCE
  sta a:LFROW,x
  bra :+
@own:
  and #31
  asl
  tax
  lda a:LFKX
  sta a:LFROW,x
:
  jsr l_rofs
  ldx z:LI
  lda a:LX0,x
  sta z:LS
  stz z:LBX
@c:
  lda z:LS
  lsr
  bcc :+
  ldx z:LBX
  bne @half         ; the second column of a block
: jsr l_block
@half:
  jsr l_cellh
  ldx z:LBX
  sta a:LROW,x
  inx
  inx
  stx z:LBX
  lda z:LS
  inc a
  and #$1fff
  sta z:LS
  ldx z:LI
  cmp a:LX1,x
  bne @c
  lda a:LX0,x       ; to the ring, cut where the two halves of the map meet
  sta z:LS
  stz z:LT
@run:
  lda z:LS
  jsr l_run
  lsr
  clc
  adc z:LS
  sta z:LS
  lda z:LT
  cmp z:LBX
  bne @run
  rts

l_run:              ; A = first column or row: LROW from LT on goes to VRAM, up to the end of the 32. -> A = T0 = bytes
  .a16
  and #31
  eor #31
  inc a
  asl
  sta z:T0
  lda z:LBX
  sec
  sbc z:LT
  cmp z:T0
  bcs :+
  sta z:T0
: ldx z:<TQW
  cpx #TQSIZE-80
  bcc :+
  lda #0
  sta f:TQ+2,x
  tax
: jsr l_addr
  ora a:LVERT
  sta f:TQ,x
  lda z:T0
  sta f:TQ+2,x
  clc
  adc z:LT
  ldy z:LT
  sta z:LT
: lda a:LROW,y
  sta f:TQ+4,x
  inx
  inx
  iny
  iny
  cpy z:LT
  bne :-
  inx
  inx
  inx
  inx
  stx z:<TQW
  lda #$ffff
  sta a:TQNV
  lda z:T0
  rts

l_addr:             ; LS, LN -> A = VRAM address of the cell. Keeps X
  .a16
  lda z:LN
  and #31
  asl
  asl
  asl
  asl
  asl
  sta z:T1
  lda z:LS
  and #31
  ora z:T1
  sta z:T1
  lda z:LS
  and #32
  beq :+
  lda #$400
: ora z:T1
  phx
  ldx z:LI
  clc
  adc f:l_base,x
  plx
  rts

l_col:              ; A = column
  .a16
  sta z:LS
  ldx z:LI
  lda a:LY0,x
  sta z:LN
  cmp a:LY1,x
  beq @r
  stz z:LBX
@c:
  lda z:LN
  lsr
  bcc :+
  ldx z:LBX
  bne @half
: jsr l_rofs
  jsr l_block
@half:
  jsr l_cellh
  ldx z:LBX
  sta a:LROW,x
  inx
  inx
  stx z:LBX
  lda z:LN
  inc a
  and #$1fff
  sta z:LN
  ldx z:LI
  cmp a:LY1,x
  bne @c
  lda a:LY0,x
  sta z:LN
  stz z:LT
@run:
  lda z:LN
  jsr l_run
  lsr
  clc
  adc z:LN
  sta z:LN
  lda z:LT
  cmp z:LBX
  bne @run
@r: rts

l_note:             ; column LS is done
  .a16
  lda z:LI
  cmp #2
  bne :+
  lda z:LS
  jmp l_newcol
: rts

l_block:            ; LS, LNR -> LH = offset of the block
  .a16
  lda z:LS
  lsr
  and z:LCM
  clc
  adc z:LNR
  sta z:LT
  xba
  and #$ff
  clc
  adc a:LFP
  pha
  lsr
  lsr
  lsr
  lsr
  cmp z:MPB
  beq :+
  sta z:MPB
  jsr l_ptr
  sta z:MP+1
: pla
  and #15
  xba
  sta z:T0
  lda z:LT
  and #$ff
  ora z:T0
  tay
  lda [MP],y
  and #$ff
  asl
  asl
  asl
  sta a:LH
  rts
l_ptr:              ; A = 4K bank -> A = high byte of the address, bank in the ROM
  .a16
  cmp #CMAPN
  bcs :+
  asl
  tax
  lda f:LMAP,x
  asl
  tax
  lda f:CPOS,x
  bne :++
: lda #ZPTR         ; not in this ROM: 4K of zeros
: rts

l_cell:             ; LS, LN, LH -> A = map word
  .a16
  lda z:LS
  and #1
  asl
  ora a:LH
  sta z:T0
  lda z:LN
  and #1
  asl
  asl
  ora z:T0
  sta z:LATT
  xba
  and #$ff
  clc
  adc a:LOP
  pha
  lsr
  lsr
  lsr
  lsr
  cmp z:BPB
  beq :+
  sta z:BPB
  jsr l_ptr
  sta z:BP+1
: pla
  and #15
  xba
  sta z:T0
  lda z:LATT
  and #$ff
  ora z:T0
  tay
  lda [BP],y
  sta z:LATT
  and #$0fff
  clc
  adc z:LUT
  sta z:KEY
  xba
  and #$ff
  clc
  adc z:LUB
  cmp z:TB
  beq :+
  sta z:TB
  cmp #CMAPN
  bcs @far
  asl
  tax
  lda f:LMAP,x
@far:
  tax
  A8
  jsr getidx2
  sta z:LKH+1
  stz z:LKH
  A16
: lda z:KEY
  and #$ff
  ora z:LKH
  cmp #$0100
  bcc @blank
  sta z:KEY
  asl
  tax
  lda f:TMAPT,x
  bne :+
  jsr l_alloc
: tax
  lda a:OWNER2-2048,x
  and #$8000        ; every line has a pixel
  sta a:LSB
  txa
  lsr
  tax
  A8
  lda a:LGEN        ; in use in this round
  cmp a:LSTAMP-1025,x
  beq :+
  sta a:LSTAMP-1025,x
  inc a:LCNT        ; how many are
  bne :+
  inc a:LCNT+1
: A16
  txa
  and #$03ff
  ora z:LPRI
  sta z:T0
  lda z:LATT
  and #$c000        ; flips: the same bits
  ora z:T0
  sta z:T0
  lda z:LATT
  and #$3000
  lsr
  lsr
  ora z:T0
  rts
@blank:
  stz a:LSB
  lda #0
  rts

; ---- A line of 8 pixels has one palette on the NES, that of the front layer with a pixel in it. A layer behind it shows its own
; pixels there with that palette, or (flag of the layer in $4200 bits 0-2) not at all if its palette is another one.
; Here by whole cells, and for layer 0 behind layer 1 only (the walls and the sky): LFRONT has a byte for each cell of layer 1,
; $80 + palette if every line of it has a pixel. 32 rows of 96: 64 columns and a copy of the first ones.
; key of a row of layer 0: columns to add << 3, bit 0 = the cell lies between two of layer 1. LKOFF: layer 1 is not there.
LKOFF   = $fffe
LKFORCE = $fffc          ; nothing is known of what the map shows

l_front:            ; LI = 0: where layer 1 is, seen from this one
  .a16
  ldx z:LI
  beq :+
  rts
: lda #LKOFF
  ldx a:.loword(REG42)+$20
  pha
  txa
  bit #$80
  beq @off
  pla
  lda a:.loword(REG42)+$27
  sec
  sbc a:.loword(REG42)+$17
  cmp a:LFRAW       ; while they move it always counts as between two: it would change twice every 8 pixels
  sta a:LFRAW
  beq :+
  ora #1
: bit #7
  beq :+
  ora #1
: and #$01f9
  pha
@off:
  pla
  sta a:LFKX
  lda a:.loword(REG42)+$29
  sec
  sbc a:.loword(REG42)+$19
  clc
  adc #4
  lsr
  lsr
  lsr
  and #31
  cmp a:LFKY
  beq :+
  sta a:LFKY
  jsr l_force
: lda a:LFCLR       ; layer 1 was drawn anew
  beq :+
  stz a:LFCLR
  jsr l_force
: rts

l_force:            ; look at every row again
  .a16
  ldx #62
  lda #LKFORCE
: sta a:LFROW,x
  dex
  dex
  bpl :-
  rts

l_fclear:
  .a16
  lda #1
  sta a:LFCLR
  ldx #32*96-2
: stz a:LFRONT,x
  dex
  dex
  bpl :-
  rts

l_frow:             ; A = row of layer 1 -> A = its place in LFRONT
  .a16
  and #31
  asl
  asl
  asl
  asl
  asl
  sta z:T0
  asl
  adc z:T0
  rts

; the word of a cell. Layer 1: notes it in LFRONT. Layer 0: looks there
l_cellh:
  .a16
  ldx z:LI
  beq l_back
  cpx #4
  bne :+
  jmp l_cell
: jsr l_cell
  pha
  lda z:LN
  jsr l_frow
  sta z:T0
  lda z:LS
  and #63
  clc
  adc z:T0
  tax
  lda 1,s
  xba
  lsr
  lsr
  and #3
  ora #$80
  ldy a:LSB
  bne :+
  lda #0
: tay
  lda z:LS
  bit #63
  bne :+
  A8
  tya
  sta a:LFRONT+64,x
  A16
: A8
  tya
  sta a:LFRONT,x
  A16
  pla
  rts
l_back:
  lda a:LFKX
  bmi l_plain
  jsr l_mask1
  lsr
  lsr
  lsr
  clc
  adc z:LS
  and #63
  pha
  lda z:LN
  clc
  adc a:LFKY
  jsr l_frow
  clc
  adc 1,s
  ply
  tax
  lda a:LFRONT,x
  sta a:LSW
  and a:LFMN
  cmp a:LFMN
  beq l_under
l_plain:
  jmp l_cell
l_under:            ; LSW = palette of the cell in front
  .a16
  jsr l_cell
  sta a:LSW2
  lda a:LSW
  and #3
  xba
  asl
  asl
  sta a:LSW
  lda a:LSW2
  and #$0c00
  cmp a:LSW
  beq @same
  lda a:.loword(REG42)
  lsr
  bcs @none
  lda a:LSW2
  and #$f3ff
  ora a:LSW
  rts
@same:
  lda a:LSW2
  rts
@none:
  lda #0
  rts
l_mask1:            ; A = key: LFMN = bits that must be set in LFRONT. Keeps A
  .a16
  pha
  lsr
  lda #$0080
  bcc :+
  lda #$8080
: sta a:LFMN
  pla
  rts

l_newcol:           ; A = column of layer 1 that has just been drawn, X = 1 or -1: the next one is not known yet
  .a16
  sta a:LFCOL
  txa
  clc
  adc a:LFCOL
  and #63
  tax
  ldy #32
: lda a:LFRONT,x
  and #$ff00
  sta a:LFRONT,x
  txa
  clc
  adc #96
  tax
  dey
  bne :-
  inc a:LFCN
  rts

l_emit:             ; LS, LN of layer 0: the cell goes to VRAM
  .a16
  jsr l_rofs
  jsr l_block
  jsr l_cellh
  pha
  jsr l_addr
  ldx z:<MQW
  sta f:MQ,x
  pla
  sta f:MQ+2,x
  txa
  clc
  adc #4
  and #MQMASK
  sta z:<MQW
  rts

l_held:             ; carry set: the map holds column LS of layer 0
  .a16
  lda z:LS
  sec
  sbc a:LX0
  jsr l_s13
  bmi @n
  lda z:LS
  sec
  sbc a:LX1
  jsr l_s13
  bpl @n
  sec
  rts
@n: clc
  rts

; layer 1 has moved over layer 0, or shows new cells: which cells of layer 0 change? A few rows per picture
LPN_    = $20            ; (l_draw is done with these)
LPO_    = $22
LYN     = $24
LYO     = $26
.segment "CODE2"
l_hide:
  .a16
  ldx z:LI
  bne @r
  lda a:LVAL
  cmp #2
  beq :+
  stz a:LFCN
@r: rts
:                   ; under the new columns of layer 1
  lda a:LFCN
  beq @rows
  stz a:LFCN
  lda a:LFKX
  bmi @rows
  lsr
  lsr
  lsr
  sta a:LSC
  lda a:LFCOL
  sec
  sbc a:LSC
  jsr l_under1
  lda a:LFKX
  lsr
  bcc @rows
  lda a:LFCOL
  sec
  sbc a:LSC
  dec a
  jsr l_under1
@rows:
  lda #LHROWS
  sta a:LHC
  lda #LHCELLS
  sta a:LHB
  lda a:LY0
  sta z:LN
@row:
  lda z:LN
  and #31
  asl
  tax
  lda a:LFROW,x
  cmp a:LFKX
  beq @next
  jsr l_mroom
  bcc @r
  jsr l_hrow
  bcc @r            ; too many cells for one picture
  dec a:LHC
  beq @r
@next:
  lda z:LN
  inc a
  and #$1fff
  sta z:LN
  cmp a:LY1
  bne @row
  lda a:LHC         ; nothing to do: draw one column again, in turn. Cells that stayed hidden after
  cmp #LHROWS       ; layer 1 came back over them are right again in half a second
  bne @q
  lda a:LFKX
  bmi @q
  lda z:<TQW
  cmp z:<TQR
  bne @q
  jsr l_croom
  bcc @q
  lda a:LSCRB
  inc a
  cmp #34
  bcc :+
  lda #0
: sta a:LSCRB
  clc
  adc a:LX0
  and #$1fff
  sta z:LS
  jsr l_held
  bcc @q
  lda #$8000
  sta a:LVERT
  lda z:LS
  jsr l_col
@q: rts

l_under1:           ; A = column of layer 0 (6 bits): cells that are behind something now
  .a16
  sec
  sbc a:LX0
  and #63
  clc
  adc a:LX0
  and #$1fff
  sta z:LS
  jsr l_held
  bcc @r
  jsr l_mroom
  bcc @r
  lda a:LFKX
  jsr l_mask1
  lda a:LY0
  sta z:LN
@c:
  lda z:LN
  clc
  adc a:LFKY
  jsr l_frow
  sta z:T0
  lda a:LFKX
  lsr
  lsr
  lsr
  clc
  adc z:LS
  and #63
  clc
  adc z:T0
  tax
  lda a:LFRONT,x
  and a:LFMN
  cmp a:LFMN
  bne :+
  jsr l_emit
: lda z:LN
  inc a
  and #$1fff
  sta z:LN
  cmp a:LY1
  bne @c
@r: rts

l_hrow:             ; row LN, X = 2 * (LN & 31). Carry clear: not finished
  .a16
  stx a:LHR
  lda a:LFROW,x
  sta a:LSROW       ; old key
  jsr l_mask1
  lda a:LFMN
  sta a:LFMO
  lda a:LFKX
  jsr l_mask1
  lda z:LN
  clc
  adc a:LFKY
  jsr l_frow
  clc
  adc #LFRONT
  sta z:LPN_
  lda a:LX0
  sta z:LS
  lda a:LSROW
  lsr
  lsr
  lsr
  clc
  adc z:LS
  and #63
  sta z:LYO
  lda a:LFKX
  lsr
  lsr
  lsr
  clc
  adc z:LS
  and #63
  sta z:LYN
@c:
  lda a:LSROW
  cmp #LKFORCE
  beq @do
  lda #0
  ldy a:LSROW
  bmi :+            ; layer 1 was not there
  ldy z:LYO
  lda (LPN_),y
  sta z:T0
  and a:LFMO
  cmp a:LFMO
  beq *+4
  stz z:T0
  lda z:T0
  and #$ff
: sta a:LSCOL
  lda #0
  ldy a:LFKX
  bmi :+
  ldy z:LYN
  lda (LPN_),y
  sta z:T0
  and a:LFMN
  cmp a:LFMN
  beq *+4
  stz z:T0
  lda z:T0
  and #$ff
: cmp a:LSCOL
  bne @do
@n:
  lda z:LYO
  inc a
  and #63
  sta z:LYO
  lda z:LYN
  inc a
  and #63
  sta z:LYN
  lda z:LS
  inc a
  and #$1fff
  sta z:LS
  cmp a:LX1
  bne @c
  ldx a:LHR
  lda a:LFKX
  sta a:LFROW,x
  sec
  rts
@do:
  dec a:LHB
  bpl :+
  ldx a:LHR         ; not finished: everything in this row once more, next time
  clc
  rts
: jsr l_emit
  bra @n

.segment "CODE2"
; KEY -> A = slot*2, queues the upload. The slots are given out in a circle. When LROUND are in use a new round starts: every layer is
; drawn again, which marks the tiles in use. Until that ends the ones of the round before stay: they are on the screen.
LROUND  = 480
l_alloc:
  .a16
  stz a:LTRY
  ldx a:LNEXT
@l:
  cpx #LEND
  bcc @in
  ldx #2050
  inc a:LTRY
  lda a:LTRY
  cmp #2
  bcc @in
  stz a:LTRY        ; seen them all: no more regard for the old ones, or a round in a hurry
  A8
  lda a:LGOLD
  cmp a:LGEN
  beq :+
  lda a:LGEN
  sta a:LGOLD
  bra @in8
: jsr l_round
  lda #1
  sta a:LWRAP
@in8:
  A16
@in:
  lda REFS,x        ; in use by the split layer
  bne @nx
  phx
  txa
  lsr
  tax
  A8
  lda a:LSTAMP-1025,x
  cmp a:LGEN
  beq @used
  cmp a:LGOLD
@used:
  A16
  bne :+
  plx
@nx:
  inx
  inx
  bra @l
: plx
  txa
  inc a
  inc a
  sta a:LNEXT
  lda a:LCNT
  cmp #LROUND
  bcc :+
  ldy z:LI          ; (not while it is black: it would begin again)
  lda a:LVAL,y
  cmp #2
  bne :+
  A8
  lda a:LGOLD
  cmp a:LGEN
  bne @busy
  pha
  jsr l_round
  pla
  sta a:LGOLD
  lda #1
  sta a:LWRAP
@busy:
  A16
:
  lda a:OWNER2-2048,x
  beq :++
  phx
  asl
  tax
  lda f:TMAPT,x     ; the entry may belong to a newer bank by now
  cmp 1,s
  bne :+
  lda #0
  sta f:TMAPT,x
: plx
: lda z:KEY
  sta a:OWNER2-2048,x
  phx
  asl
  tax
  lda 1,s
  sta f:TMAPT,x
  asl
  asl
  ora #$4000
  sta z:T1
  lda z:KEY
  jsr tq_put
  plx
  jsr tsolid
  txa
  rts

.segment "CODE2"
tsolid:             ; has every line of the tile that was queued last a pixel? Bit 15 of its owner. X = slot * 2
  .a16
  phx
  ldx z:<TQW
.repeat 8,I
  lda a:.loword(TQ)-16+I*2,x
  beq :+
.endrepeat
  plx
  lda a:OWNER2-2048,x
  ora #$8000
  sta a:OWNER2-2048,x
  rts
: plx
  rts
.segment "CODE"
