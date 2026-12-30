; SotN NES (mapper 666) -> SNES SA-1 + MSU-1.
; The SA-1 runs the game's own 6502 code in emulation mode. Every access to NES
; hardware was replaced by COP #sig; cop_h below performs it. See docs/DESIGN.md.
.p816
.smart -
.include "vars.inc"

.macro A8
  sep #$20
  .a8
.endmacro
.macro A16
  rep #$20
  .a16
.endmacro
.macro XY16
  rep #$10
  .i16
.endmacro

.segment "CODE"
  jmp a:fb63            ; $8000, $8003: build.py patches the game's bank switch to come here
  jmp a:fb127
; ====================================================================== S-CPU
reset:
  sei
  clc
  xce
  rep #$30
  .a16
  .i16
  ldx #$1fff
  txs
  lda #0
  tcd
  A8
  pha
  plb
  lda #$8f
  sta $2100
  stz $4200
  stz $420c
  lda #$20          ; hold SA-1 in reset
  sta $2200
  stz $2201
  lda #4            ; C0-FF = megabytes 5-8 (graphics, tables); 00-3F, 80-BF stay on 1-4
  sta $2220
  inc a
  sta $2221
  inc a
  sta $2222
  inc a
  sta $2223
  stz $2224
  lda #$80
  sta $2226         ; S-CPU may write BW-RAM
  stz $2228
  lda #$ff
  sta $2229
  ; clear I-RAM, BW-RAM bank 41-43 (40 holds the save)
  ldx #$07fe
: stz $3000,x
  stz $3001,x
  dex
  dex
  bpl :-
  A16
  ; $40:0000-3FFF is the cartridge RAM with the save: the game expects zeros the
  ; first time, a new battery RAM holds anything
  ldx #$4000
  lda f:MAGIC
  cmp #$4f53        ; "SOTN"
  bne :+
  lda f:MAGIC+2
  cmp #$4e54
  beq :++
: ldx #0
: lda #0
: sta f:$400000,x
  inx
  inx
  bne :-
  tax
: sta f:$410000,x
  inx
  inx
  bne :-
  lda #$4f53
  sta f:MAGIC
  lda #$4e54
  sta f:MAGIC+2
  A8
  ; registers
  ldx #$2101
: stz $00,x
  inx
  cpx #$2115
  bne :-
  ldx #$2123
: stz $00,x
  inx
  cpx #$2134
  bne :-
  lda #$02
  sta $2101         ; OBJ 8x8, tiles at $4000
  lda #$00
  sta $2105         ; mode 0
  lda #$21
  sta $2107         ; BG1 map $2000, 64x32
  lda #$7c
  sta $2108         ; BG2 map $7C00 (split layer) or $2800 (layer 2)
  lda #$31
  sta $2109         ; BG3 map $3000: layer 1
  lda #$39
  sta $210a         ; BG4 map $3800: layer 0
  lda #$60          ; BG1 tiles at $0000, the others at $6000
  sta $210b
  lda #$66
  sta $210c
  lda #$e0
  sta $2132
  lda #$30
  sta $2130
  lda #$80
  sta $2115
  ; clear VRAM, CGRAM, OAM
  ldx #0
  stx $2116
  stx $1f00
  ldx #$1f00
  stx $4302
  stz $4304
  lda #$09
  sta $4300
  lda #$18
  sta $4301
  ldx #0
  stx $4305
  lda #1
  sta $420b
  stz $2121
  ldx #512
: stz $2122
  dex
  bne :-
  stz $2102
  stz $2103
  ldx #256
  lda #$f0
: stz $2104
  sta $2104
  dex
  bne :-
  ldx #32
: stz $2104
  dex
  bne :-
  jsr spc_boot
  ; the table of the voice clips (start of the MSU-1 data file), once: a search in the file takes many ms
  ldx #0
  lda #0
: sta f:W_VTAB,x
  inx
  cpx #4096
  bne :-
  lda $2002
  cmp #'S'
  bne @nomsu
  ldx #0
  stx $2000
  stx $2002
: lda $4212         ; at most two seconds
  bpl :-
: lda $4212
  bmi :-
  bit $2000
  bpl @found
  inx
  cpx #120
  bne :--
  bra @nomsu
@found:
  ldx #0
: lda $2001
  sta f:W_VTAB,x
  inx
  cpx #4096
  bne :-
@nomsu:
  ; copy WRAM code
  ldx #0
: lda f:WIMG,x
  sta f:$7e0000+__WCODE_RUN__,x
  inx
  cpx #__WCODE_SIZE__
  bne :-
  ldx #.loword(sa1_reset)
  stx $2203
  ldx #.loword(sa1_nmi)
  stx $2205
  ldx #.loword(sa1_nmi)
  stx $2207
  jml f:$7e0000+w_main

.segment "CODE2"
.include "spcboot.inc"
.segment "CODE"

; ---- runs from WRAM so the SA-1 has the ROM for itself
.macro mark n
.ifdef DEBUG
  pha
  phx
  lda #n
  jsr w_mark
  plx
  pla
.endif
.endmacro
.segment "WCODE"
w_main:
  .a8
  .i16
  lda #1
  sta $4200         ; joypad autoread
  stz W_FC
  stz W_TRK
  stz W_QUIET
  stz W_FREE
  stz W_DARK
  stz W_LIDLE
  ldx #$8f
: stz W_R,x
  dex
  bpl :-
  lda #$ff
  sta W_PTICK
  lda #1            ; no message before the SA-1 can take it: it clears this when it is ready
  sta IR+NMIACK
  stz $2200         ; start the SA-1
frame:
: lda $4210         ; vblank began since the last look (and is not over)
  bpl :-
  inc W_FC
  mark 1
  jsr w_upload
  mark 2
: lda $4212
  lsr
  bcs :-
  ldx $4218
  stx IR+PADRAW
  lda #$11          ; message 1: vblank
  jsr w_send
  mark 3
  ldx #38
  jsr w_line
@irq:               ; message 3: scanline IRQ, repeated while the game masks it
  jsr w_slen
  beq @noirq
  bcs @noirq        ; it is for the bottom of the picture
  lda IR+NMIACK
  bne :+
  lda #$13
  jsr w_send
: ldx #100
  jsr w_past
  bcc @irq
@noirq:
  mark 4
@nmi:               ; the picture is complete when the game's vblank handler ends
  lda IR+NMIACK
  bne @busy
  lda IR+INNMI
  bne @busy
  jsr w_slen        ; a slow handler asks for its scanline IRQ after line 38: without it the
  beq @conv         ; picture would have the scroll of the status bar
  bcs @conv
  lda #$13
  jsr w_send
@busy:
  ldx #100
  jsr w_past
  bcc @nmi
@conv:
  lda #$14          ; message 4: sprites and palette
  jsr w_send
  mark 5
  stz W_ASK
  jsr w_sound       ; (asks for the map between channels)
  mark 6
: jsr w_poll
  lda W_ASK
  beq :-
  mark 7
@late:              ; scanline IRQ at the bottom (the castle has one at line 238)
  jsr w_slen
  beq @done
  bcc @done
  lda $4212
  bmi @done
  ldx #200
  jsr w_past
  bcc @late
  lda IR+NMIACK
  bne :+
  lda #$13
  jsr w_send
: ldx #220
  jsr w_past
  bcc @late
@done:
  mark 9
  jmp frame

tmrow:              ; A = lines, B = layers, X = table index
  .a8
  cmp #128
  bcc :+
  sbc #127
  pha
  lda #127
  jsr :+
  pla
: sta W_TM,x
  inx
  xba
  sta W_TM,x
  xba
  inx
  rts

.ifdef DEBUG
w_mark:             ; ring of 8-byte records: event, picture, line
  pha
  lda f:$41b400
  A16
  and #$7f          ; ($b500-$b6ff: the owners of the sprite tiles are at $b800)
  asl
  asl
  tax
  A8
  lda 1,s
  sta f:$41b500,x
  lda W_FC
  sta f:$41b501,x
  lda $213f
  lda $2137
  lda $213d
  sta f:$41b502,x
  lda $213d
  and #1
  sta f:$41b503,x
  lda f:$41b400
  inc a
  sta f:$41b400
  pla
  rts
.endif

w_poll:             ; message 5: convert the map, if the game has finished its work and waits
  lda W_ASK
  bne @r
  phx
  jsr w_slen        ; a picture that is late: its scanline IRQ is still to come, the scroll is the one of the status bar
  beq :+
  bcs :+
  ldx #150
  jsr w_past
  bcs :+
  lda IR+NMIACK
  ora IR+INNMI
  bne @n
  lda #$13
  jsr w_send
  bra @n
:
  stz IR+IDLEF
  lda #$15
  jsr w_send
: lda IR+NMIACK
  bne :-
  lda IR+IDLEF
  bne @y
  lda W_LIDLE
  beq @busy
  ldx #125
  jsr w_past
  bcc @n
  lda #$16          ; message 6: half of a big change can be there. Show it with the next picture
  bra @send
@busy:              ; a game that never waits: like message 5, now
  ldx #100
  jsr w_past
  bcc @n
  lda IR+MASK
  and #$18
  beq @blk
  lda f:PALNZ+$410000
  ora f:PALNZ+$410001
  bne :+
@blk:
  lda #$16          ; it loads with every colour black: the map can wait, the load is shorter
  bra @send
: lda #$12
@send:
  jsr w_send
  stz W_LIDLE
  bra @a
@y: lda #1
  sta W_LIDLE
@a: lda #1
  sta W_ASK
@n: plx
@r: rts

w_slen:             ; zero set: no scanline IRQ wanted. Carry set: line 200 or later
  lda f:REG41+$50
  cmp #200
  lda IR+SLEN
  rts

w_send:             ; the SA-1 must have taken the last message, or it is lost
  xba
: lda IR+NMIACK
  bne :-
  inc a
  sta IR+NMIACK
  xba
  sta $2200
  rts

w_past:             ; carry set when the beam is at line X or later
  stx W_T
  lda $213f
  lda $2137
  lda $213d
  sta W_T+2
  lda $213d
  and #1
  sta W_T+3
  ldx W_T+2
  cpx W_T
  rts

w_line:             ; wait for scanline X of the picture
  stx W_T
: lda $4212
  bmi :-
: lda $213f
  lda $2137
  lda $213d
  sta W_T+2
  lda $213d
  and #1
  sta W_T+3
  ldx W_T+2
  cpx W_T
  bcc :-
  rts

w_upload:
  lda IR+FRDY
  bne :+
  lda IR+CONVB      ; a conversion that ends a little late still makes this vblank
  beq @miss
  ldx #238
  jsr w_past
  bcc w_upload
@miss:
  rts
: lda IR+OMASK
  and #$18
  beq @off
  lda IR+BUSY
  beq @on
@off:
  lda #$8f
  sta $2100
  stz $420c
  lda #1
  sta W_FREE
  lda #8
  sta W_DARK
  bra @go
@on:
  stz W_FREE
  jsr w_time        ; the vblank is nearly over: all of it waits, or a part would be lost
  bcs @miss
@go:
  ; OAM
  stz $2102
  stz $2103
  ldx #$0400
  stx $4300
  ldx #OAMBUF
  stx $4302
  lda #$41
  sta $4304
  ldx #512
  stx $4305
  lda #1
  sta $420b
  ; palette
  lda IR+OPALD
  beq @nopal
  stz IR+OPALD
  ldx #$2200
  stx $4300
  ldx #PALBUF
  stz $2121
  jsr palblk
  lda #32
@bgp:               ; the palettes of the background, again for BG2, BG3 and BG4
  pha
  sta $2121
  ldx #PALBUF
  jsr palblk
  pla
  clc
  adc #32
  bpl @bgp
  ldy #0
: tya
  asl
  asl
  asl
  asl
  ora #$80
  sta $2121
  A16
  tya
  asl
  asl
  asl
  adc #PALBUF+32
  tax
  A8
  stx $4302
  ldx #8
  stx $4305
  lda #1
  sta $420b
  iny
  cpy #4
  bne :-
: tya               ; sprite palettes 4-7: the colour mode of $4176-$4178
  asl
  asl
  asl
  asl
  ora #$80
  sta $2121
  A16
  tya
  asl
  asl
  asl
  adc #PALALT-32
  tax
  A8
  stx $4302
  ldx #8
  stx $4305
  lda #1
  sta $420b
  iny
  cpy #8
  bne :-
@nopal:
  jsr w_regs
  jsr w_native
  ; tiles: runs of data in a ring
  ldx #$1801
  stx $4300
  lda #$41
  sta $4304
  A16
  phd
  lda #$4300
  tcd
  ldy #1            ; ($420c = 0: the end of this routine sets it again)
  ldx IR+TQR
  A8
  jsr w_time
  A16
  bcs @tlate
@tl:
  .a16
  cpx IR+TQW
  beq @tdone
  lda f:TQ+2,x
  bne :+
  tax
  bra @tl
: sta z:$05
  txa
  clc
  adc #.loword(TQ)+4
  sta z:$02
  lda f:TQ,x
  sta $2116
  bmi @tcol
  sty $420b
@tn:
  lda z:$02         ; the DMA leaves the address of the next run
  sec
  sbc #.loword(TQ)
  tax
  A8
  jsr w_time
  A16
  bcc @tl
@tlate:
  A8
  pld
  stx IR+TQR
  bra @regs         ; out of time: map entries must wait for their tiles
@tcol:              ; a column of a map
  .a16
  A8
  lda #$81
  sta $2115
  sty $420b
  lda #$80
  sta $2115
  A16
  bra @tn
@tdone:
  A8
  pld
  stx IR+TQR
  ldx IR+MQR
  ldy #0
  jsr w_time
  bcs @mdone
@ml:
  cpx IR+MQW
  beq @mdone
  A16
  lda f:MQ,x
  bpl :+
  jmp @row
: 
  sta $2116
  lda f:MQ+2,x
  sta $2118
@mnext:
  txa
  clc
  adc #4
  and #MQMASK
  tax
  A8
  iny               ; look at the beam every 4 entries only
  tya
  and #3
  bne @ml
  jsr w_time
  bcc @ml
  bra @mdone
@mdone:
  stx IR+MQR
@regs:
  lda W_FREE
  bne @done
  lda W_HD
  sta $420c
  lda W_DARK        ; keep black until everything reached VRAM after a blank
  beq @lit
  dec W_DARK        ; (some pictures at most: the story never leaves the queue empty)
  ldx IR+TQR
  cpx IR+TQW
  bne @done
  ldx IR+MQR
  cpx IR+MQW
  bne @done
  stz W_DARK
@lit:
  lda #$0f
  sta $2100
@done:
  stz IR+FRDY
  rts
@row:               ; 32 map words. Rows in a run go with one DMA, up to 8 (3 lines)
  .a16
  and #$7fff
  sta $2116
  lda f:MQ+2,x
  sta $4302
  lda #64
  sta W_T
  jsr w_rowp
@rm:
  lda f:MQ,x
  clc
  adc #32
  sta W_T+2
  txa
  clc
  adc #4
  and #MQMASK
  cmp IR+MQW
  beq @rgo
  txy
  tax
  lda f:MQ,x
  cmp W_T+2
  beq @rn
  sec               ; one row between them that has not changed: it goes too, a DMA more costs as much
  sbc #32
  cmp W_T+2
  bne @rb
  lda W_T
  cmp #512-64
  bcs @rb
  adc #64
  sta W_T
@rn:
  jsr w_rowp
  lda W_T
  clc
  adc #64
  sta W_T
  cmp #512
  bcc @rm
  bra @rgo
@rb:
  tyx
@rgo:
  lda W_T
  sta $4305
  A8
  lda #$41
  sta $4304
  lda #1
  sta $420b
  A16
  ldy #3            ; and then look at the beam
  jmp @mnext
  .a8
w_rowp:             ; entry X of MQ goes now. Before the DMA: a change from now on queues the row again
  .a16
  phx
  lda f:MQ,x
  lsr
  lsr
  lsr
  lsr
  lsr
  and #$ff
  tax
  A8
  lda #0
  sta f:ROWP,x
  A16
  plx
  rts
  .a8
w_regs:             ; scroll and HDMA tables. Before the tiles: a late table is a picture with a wrong scroll
  .a8
  lda IR+OSCRX
  sta $210d
  lda IR+OSCRX+1
  sta $210d
  lda IR+OSCRY+1    ; two pages side by side, or one above the other
  and #2
  lsr
  adc #$21
  sta $2107
  ; HDMA tables: BG1 vertical scroll with the 240-line wrap, layer split
  A16
  lda IR+OSCRY      ; nes line shown at the top = scry + 8
  clc
  adc #7
  sta W_T
  A8
  ldx #0
  A16
  lda W_T           ; its high byte is the page, when they are one above the other
  and #$ff
  eor #$ffff
  sec
  adc #239          ; lines until the wrap
  A8
  bmi @wrapped
  beq @wrapped
  cmp #224
  bcs @nowrap
  cmp #128
  bcc :+
  sbc #127
  pha
  lda #127
  jsr vrow
  pla
: jsr vrow
@wrapped:
  A16
  lda W_T
  clc
  adc #16
  sta W_T
  A8
@nowrap:
  lda #1
  jsr vrow
  stz W_HV,x
  lda #$c0
  sta W_HD
  lda f:LOON
  beq :+
  jmp w_layers
:                   ; no layers: BG2 is the split layer in all the picture
  lda #$7c
  sta $2108
  stz $210f
  stz $210f
  lda #7
  sta $2110
  stz $2110
  ; TM table
  ldx #0
  lda IR+OSPLIT
  cmp IR+OSPL0
  bcs @plain
  sbc #7            ; (carry clear) it wraps: the layer is at the top and at the bottom
  bcs :+
  lda #0
: sta W_T
  beq :+
  jsr spval
  xba
  lda W_T
  jsr tmrow
: lda IR+OSPL0
  sec
  sbc #8
  bcs :+
  lda #0
: cmp #224
  bcs @nosplit
  sbc W_T           ; (carry clear)
  bcc @bot
  inc a
  beq @bot
  sta W_T+1
  jsr tmval
  xba
  lda W_T+1
  jsr tmrow
@bot:
  jsr spval
  bra @last
@plain:
  sec
  sbc #8
  beq @nosplit
  bcc @nosplit
  sta W_T+1         ; first SNES line below the split layer
  lda IR+OSPL0
  sbc #8
  bcs :+
  lda #0
: cmp W_T+1
  bcs @nosplit
  sta W_T           ; its first line
  tay
  jsr tmval
  xba
  lda W_T
  beq :+
  jsr tmrow
: jsr spval
  xba
  lda W_T+1
  sec
  sbc W_T
  jsr tmrow
@nosplit:
  jsr tmval
@last:
  xba
  lda #1
  jsr tmrow
  stz W_TM,x
w_hd:
  ldx #$0e02
  stx $4360
  ldx #W_HV
  stx $4362
  lda #$7e
  sta $4364
  ldx #$2c00
  stx $4370
  ldx #W_TM
  stx $4372
  lda #$7e
  sta $4374
  rts
; a picture with the three layers. Bands of lines: split layer, layers, plain background
w_layers:
  .a8
  lda f:LOH+2       ; BG3 = layer 1, BG4 = layer 0
  sta $2111
  lda f:LOH+3
  sta $2111
  lda f:LOV+2
  sta $2112
  lda f:LOV+3
  sta $2112
  lda f:LOH
  sta $2113
  lda f:LOH+1
  sta $2113
  lda f:LOV
  sta $2114
  lda f:LOV+1
  sta $2114
  lda #$f0
  sta W_HD
  ldx #0
  ldy #0            ; Y = index in W_BS, X = index in W_SC and W_TM
  lda #8
  sta W_Y           ; line of the NES
@seg:
  lda #232          ; where this band ends: the nearest border below
  sta W_T
  lda IR+OSPL0
  jsr @near
  lda IR+OSPLIT
  jsr @near
  lda f:LOY0
  jsr @near
  lda f:LOY1
  jsr @near
  ; what it shows
  lda IR+OSPL0
  cmp IR+OSPLIT
  beq @nsp
  bcs @wrap
  lda W_Y           ; from OSPL0 to OSPLIT
  cmp IR+OSPL0
  bcc @nsp
  cmp IR+OSPLIT
  bcs @nsp
@sp:
  jsr spval
  jsr @rows
  lda #$7c
  jsr @sc
  bra @next
@wrap:
  lda W_Y
  cmp IR+OSPL0
  bcs @sp
  cmp IR+OSPLIT
  bcc @sp
@nsp:
  lda W_Y
  cmp f:LOY0
  bcc @pl
  cmp f:LOY1
  bcs @pl
  lda IR+OMASK      ; the layers
  pha
  and #$08
  beq :+
  lda f:LOON
: sta W_T+1
  pla
  and #$10
  ora W_T+1
  jsr @rows
  lda #$29
  jsr @sc
  bra @next
@pl:
  jsr tmval
  jsr @rows
  lda #$7c
  jsr @sc
@next:
  lda W_T
  sta W_Y
  cmp #232
  beq *+5
  jmp @seg
  lda #0
  sta W_TM,x
  sta W_SC,x
  sta W_BS,y
  ldx #$0800        ; map of BG2
  stx $4350
  ldx #W_SC
  stx $4352
  lda #$7e
  sta $4354
  ldx #$0f03        ; its scroll
  stx $4340
  ldx #W_BS
  stx $4342
  sta $4344
  jmp w_hd
@near:              ; W_T = min(W_T, A), if A is below W_Y
  cmp W_Y
  beq :+
  bcc :+
  cmp W_T
  bcs :+
  sta W_T
: rts
@rows:              ; A = layers. One row in each table, two when it has more than 127 lines
  sta W_T+1
  lda W_T
  sec
  sbc W_Y
  sta W_T+3         ; lines
  rts
@sc:                ; A = map of BG2
  sta W_T+2
@one:
  lda W_T+3
  cmp #128
  bcc :+
  lda #127
: sta W_TM,x
  sta W_SC,x
  sta W_BS,y
  pha
  inx
  iny
  lda W_T+1
  sta W_TM,x
  lda W_T+2
  sta W_SC,x
  inx
  cmp #$29
  beq @l2
  lda #0
  sta W_BS,y
  sta W_BS+1,y
  sta W_BS+3,y
  lda #7
  sta W_BS+2,y
  bra :+
@l2:
  lda f:LOH+4
  sta W_BS,y
  lda f:LOH+5
  sta W_BS+1,y
  lda f:LOV+4
  sta W_BS+2,y
  lda f:LOV+5
  sta W_BS+3,y
: iny
  iny
  iny
  iny
  pla
  sta W_T+4
  lda W_T+3
  sec
  sbc W_T+4
  sta W_T+3
  bne @one
  rts
spval:              ; the split layer and OBJ
  lda IR+OMASK
  and #$10
  ora #$02
  rts
tmval:              ; NES mask -> BG1 + OBJ
  lda IR+OMASK
  pha
  lsr
  lsr
  lsr
  and #1
  sta W_T+2
  pla
  and #$10
  ora W_T+2
  rts
vrow:
  sta W_HV,x
  A16
  lda W_T
  sta W_HV+1,x
  A8
  inx
  inx
  inx
  rts
; native rooms (native.s): what VRAM should hold (NWANT) against what it holds (W_NH). The data goes straight from the ROM
w_native:
  .a8
  lda f:NSTATE+$410000
  cmp #3
  beq @on
  lda W_NON
  beq @r
  stz W_NON
  ldx #23           ; VRAM belongs to others now
: stz W_NG,x
  dex
  bpl :-
  A16
  lda #0
  ldx #10
: sta f:NDONE+$410000,x
  dex
  dex
  bpl :-
  A8
@r: rts
@on:
  inc W_NON
  bne :+
  inc W_NON
: ldx #$2200
  stx $4300
  lda #80
  sta $2121
  ldx #NPALX
  jsr palblk
  ldx #$1801
  stx $4300
  ldx #0
@job:
  A16
  lda f:NWANT+$410000,x
  beq @next
  cmp W_NH,x
  beq @next
  cmp W_NG,x
  beq @go
  sta W_NG,x        ; another one
  sta W_NP,x
  lda #0
  sta W_NH,x
  cpx #6            ; (the next picture of a layer: the last one stays until its data is over it)
  bcs @go
  sta f:NDONE+$410000,x
  sta W_NH+6,x      ; its pictures go to the same place
  sta W_NG+6,x
  sta f:NDONE+$410006,x
@go:
  txy
  ldx W_NP,y
  lda f:$f70000,x
  bne @chunk
  tyx
  lda W_NG,x
  sta W_NH,x
  sta f:NDONE+$410000,x
@next:
  .a16
  A8
  inx
  inx
  cpx #12
  bne @job
  rts
@chunk:
  .a16
  sta $4305
  lda f:$f70006,x
  sta $2116
  lda f:$f70002,x
  sta $4302
  A8
  lda f:$f70004,x
  sta $4304
  lda W_FREE
  bne :+
  lda $213f         ; 1 KB takes 6 lines
  lda $2137
  lda $213d
  xba
  lda $213d
  lsr
  bcs @r2
  xba
  cmp #225
  bcc @r2
  cmp #251
  bcs @r2
: lda #1
  sta $420b
  A16
  txa
  clc
  adc #8
  sta W_NP,y
  tyx
  bra @go
@r2:
  .a8
  rts
palblk:
  stx $4302
  lda #$41
  sta $4304
  ldx #32
  stx $4305
  lda #1
  sta $420b
  rts
w_time:             ; carry set when the blanking time is nearly over
  lda W_FREE
  bne @ok
  lda $213f
  lda $2137
  lda $213d
  xba
  lda $213d
  lsr
  bcs @r            ; line >= 256
  xba
  cmp #225
  bcc @late
  cmp #255
@r: rts
@ok: clc
  rts
@late: sec
  rts

.include "sound.inc"

.segment "CODE"
; ======================================================================= SA-1
sa1_reset:
  sei
  clc
  xce
  rep #$30
  .a16
  .i16
  ldx #$01ff
  txs
  lda #0
  tcd
  A8
  pha
  plb
  lda #$ff
  sta $222a
  lda #$80
  sta $2227
  stz $2225
  stz $2209
  stz $2230
  ldx #stubs_end-stubs-1
: lda stubs,x
  sta COPENT,x
  dex
  bpl :-
  ldx #entstub_end-stubs_end-1
: lda stubs_end,x
  sta ENTSTUB,x
  dex
  bpl :-
  ldx #.loword(EXSTUB)
  stx EXITV
  ldx #.loword(RTIOP)
  stx RTIV
  ldx #nmiret_end-nmiret-1
: lda nmiret,x
  sta NMIRET,x
  dex
  bpl :-
  lda #0
  sta f:ZPSAVE+11
  stz INNMI
  stz VREQ
  stz CONVB
  lda #$d4
  sta VSTAT
  ldx #$ffff
  phx
  A16
  txa
  sta f:WTAG
  sta f:WTAG+2
  sta f:WTAG+4
  sta f:WTAG+6
  lda #8
  sta f:$410000|OHAND
  sta f:$410000|THAND
  A8
  plx
  inx
  stx BN
  dex
  stx B
  stx E
  ldx #3
  stx EN
  jsr bankset
  jsr regs_init
  lda #$10
  sta $220b
  sta $220a
  lda #1            ; the game starts like the end of a trap: a message that comes before its first
  sta INTRAP        ; instruction waits in PEND (it used to return to bank 0: black screen)
  ldx $fffc         ; DBR = first pair bank
  stx EA
  ldx #0
  txy
  sep #$30
  .i8
  sec
  xce
  lda EA+1
  pha
  lda EA
  pha
  lda #$34
  pha
  lda #0
  pha
  stz NMIACK        ; ready for messages
  jml [EXITV]
  .i16

stubs:              ; COPENT and EXSTUB run from I-RAM, visible in every program bank
  inc INTRAP
  jml f:cop_h
  stz INTRAP        ; EXSTUB: stack = A, P, PCL, PCH of the game
  lda PEND
  bne :+
  pla
  rti
: jml f:nmi_late
stubs_end:
  stz INTRAP        ; ENTSTUB. From here an NMI finds the bank of the game in PBR
  jmp (ENTP)
entstub_end:
.assert stubs_end-stubs = 21 && entstub_end-stubs_end = 6, error
RTIOP = EXSTUB+9
nmiret:             ; copied to NMIRET
  inc INTRAP
  jml f:nmi_out
nmiret_end:
.assert nmiret_end-nmiret = 7, error
nmi_out:            ; E mode, registers and interrupt frame of the interrupted program
  .a8
  .i8
  pha
  lda f:ZPSAVE+11
  beq :++
  phx
  ldx #10
: lda f:ZPSAVE,x
  sta $89,x
  dex
  bpl :-
  plx
  lda #0
  sta f:ZPSAVE+11
: lda f:ZPSAVE+12
  beq :+
  sta WTOG
  lda f:ZPSAVE+13
  sta TREG+1
: lda f:WPEND+2
  beq :+
  lda f:WPEND+1
  sta f:REG41+6
  lda #1
  sta f:WPEND
: stz INNMI
  jml [EXITV]
  .i16

regs_init:
  A16
  lda #0
  sta f:NSTATE+$410000
  sta f:NBAN+$410000
  lda #LEND
  sta f:NLIM+$410000
  A8
  jsr pfull
  lda #1            ; (tile cache of the layers: 0 would be the mark of every slot)
  sta f:LGEN+$410000
  sta f:LGOLD+$410000
  ldx #7
: txa
  sta f:REG41+$40,x
  dex
  bpl :-
  lda #1
  sta f:REG41+$27
  sta f:REG41+$29
  lda #0
  ldx #$ff          ; (16-bit X)
: sta f:ROWP,x
  dex
  bpl :-
  rts

; ---- COP: E mode, PBR 0, D 0, DBR = game bank, stack: PCH PCL P
cop_h:
  .a8
  .i8
  pha
  clc
  xce
  stx SVX
  sty SVY
  rep #$30
  .a16
  .i16
  lda 3,s
  tax
  dex
  lda a:$0000,x     ; signature, following byte
  sta SIG
.ifdef DEBUG
  lda f:$41b266
  and #$ff
  tax
  sta f:$41b002,x
  lda 3,s
  sta f:$41b000,x
  lda CURB
  sta f:$41b004,x
  lda 1,s
  sta f:$41b006,x
  txa
  clc
  adc #8
  and #$ff
  sta f:$41b266
  lda SIG
.endif
  and #$00ff
  asl
  tax
  jmp (sigtab,x)

trap_exit:          ; any M/X
  sep #$30
  .a8
  .i8
  ldx SVX
  ldy SVY
  sec
  xce
  jml [EXITV]
  .i16

brk_h:              ; stray BRK: leave everything in place for a post-mortem
  .a8
  .i8
  tsx
  stx $07f6
@h:
  stz $220a
  bra @h
  .i16

; ---- NMI from the S-CPU: message 1 = vblank, 2 = convert, 3 = scanline IRQ.
; $220A is not used as a mask: emulators can deliver an NMI some instructions
; after it was masked. INTRAP defers it instead, whatever the M/X/E state is.
sa1_nmi:
  php
  .a8
  .i8
  sep #$20
  pha
  lda #$10
  sta f:$00220b
  lda f:NMIACK      ; 0: a message that was done already. An emulator can deliver it
  beq @old          ; again when $220B is written to clear the flag of the DMA
  lda f:INTRAP
  bne @defer
  lda 5,s           ; stopped before the first instruction of the entry: as if it were in the stub
  cmp #>entry
  bne :+
  lda 4,s
  cmp #<entry
  bne :+
  lda #<COPENT
  sta 4,s
  lda #>COPENT
  sta 5,s
:
  lda f:$002301
  and #$0f
  sta f:PEND
  pla
  plp
  pha               ; as if the game had been stopped by a trap
  bra nmi_late
@old:
  lda f:INTRAP
  bne @back
  pla
  plp
  pha
  inc INTRAP
  jml [EXITV]
@defer:
  lda f:PEND
  cmp #3
  bne :+
  lda #1
  sta f:LINEP
: lda f:$002301
  and #$0f
  sta f:PEND
@back:
  lda 5,s           ; PCH: $07 = one of the I-RAM stubs, always E mode
  cmp #$07
  beq @stub
  pla
  plp
  rti
@stub:
  pla
  plp
  jml [RTIV]

nmi_late:           ; E mode, stack = A and the game's interrupt frame
  lda PEND
  stz PEND
  sta VAL
  lda SLEN
  beq :+
  lda f:LINEP       ; a line IRQ that could not enter yet goes before the picture is converted
  beq :+
  lda VAL
  cmp #4
  beq :+
  cmp #1
  beq :+
  lda 2,s
  and #$04
  bne :+
  jmp @sl
: lda VAL
  cmp #2
  bne *+5
  jmp @conv
  bcc @vbl
  cmp #4
  bne :+
  jmp @conv
: bcs *+5
  jmp @sl
  cmp #6
  bne *+5
  jmp @conv
  jmp @idle
@vbl:
  lda #$80
  sta VBL
  bit CTRL
  bmi *+5
  jmp @no
  phx
  tsx
  lda INNMI         ; the handler is not reentrant. The NES always finishes it
  beq @take         ; in time; here a slow one drops the next vblank
  cpx INNMI
  bcs @take         ; that handler was abandoned (the game reset its stack)
  plx
.ifdef DEBUG
  lda f:$41b200
  inc a
  sta f:$41b200
.endif
  jmp @no
@take:
  stx INNMI
  lda #0
  sta f:LINEP
  lda WTOG          ; a slow program can be here between the two halves of $2006
  sta f:ZPSAVE+12
  lda TREG+1
  sta f:ZPSAVE+13
  stz WTOG
  lda f:WPEND       ; the same between $4106 and $4116
  beq :+
  lda f:REG41+6
  sta f:WPEND+1
  lda #1
: sta f:WPEND+2
  lda #0
  sta f:ZPSAVE+11
  lda STORYON       ; this handler shares its pointers with the program. On the NES it
  beq @nosave       ; never meets a fill in progress; here the fills take longer
  sta f:ZPSAVE+11
  ldx #10
: lda $89,x
  sta f:ZPSAVE,x
  dex
  bpl :-
@nosave:
  plx
  pla
  sta VAL
  lda #>NMIRET
  pha
  lda #<NMIRET
  pha
  php
  inc INTRAP        ; no window with INTRAP = 0 outside the game's bank
  stz NMIACK
  lda NMIV
  sta ENTP
  lda NMIV+1
  sta ENTP+1
  lda NMIV+2
  pha
  pea ENTSTUB-1
  lda VAL
  sei               ; as the interrupt of the NES does: or the line IRQ enters again
  rtl
@slw:               ; the program has interrupts off: the line IRQ waits, as in the NES
  lda #1
  sta f:LINEP
  bra @no
@sl:
  lda 2,s
  and #$04
  bne @slw
  sta f:LINEP
  inc INTRAP
  stz NMIACK
  pla
  sta VAL
  lda IRQV
  sta ENTP
  lda IRQV+1
  sta ENTP+1
  lda IRQV+2
  pha
  pea ENTSTUB-1
  lda VAL
  sei               ; as the interrupt of the NES does: or the line IRQ enters again
  rtl
@no:
  inc INTRAP
  stz NMIACK
  jml [EXITV]
@idle:              ; is the game in a loop of loads, compares and a branch back?
  inc INTRAP
  phx
  lda 4,s
  sta EA
  lda 5,s
  sta EA+1
  bpl @work2        ; (code in RAM)
  clc
  xce
  rep #$10
  .i16
  phb
  lda CURB
  pha
  plb
  ldx EA
  lda #4
  sta EA+2
@op:
  lda a:$0000,x
  cmp #$a5          ; two bytes
  beq @i2
  cmp #$c5
  beq @i2
  cmp #$24
  beq @i2
  cmp #$c9
  beq @i2
  cmp #$ad
  beq @i3
  cmp #$cd
  beq @i3
  cmp #$2c
  beq @i3
  and #$1f
  cmp #$10
  bne @work
  lda a:$0001,x
  cmp #$f0
  bcc @work
  lda #1
  bra @got
@i3:
  inx
@i2:
  inx
  inx
  dec EA+2
  bne @op
@work:
  lda #0
@got:
  plb
  sta f:IDLEF
  sep #$10
  .i8
  sec
  xce
  lda IDLEF
  beq @work2
  lda #2
  sta VAL
  plx
  dec INTRAP
  bra @conv
@work2:
  plx
  stz NMIACK
  jml [EXITV]
@conv:
  inc INTRAP
  stz NMIACK
  clc
  xce
  phx
  phy
  rep #$30
  .a16
  .i16
  phb
  lda #$0700
  tcd
  A8
  lda #$41
  pha
  plb
  A16
  ldx #$3e
: lda f:$000700,x
  sta CSAVE,x
  dex
  dex
  bpl :-
  A8
  lda f:VAL
  cmp #4
  bne :+
  jsr convert1
  bra :++
: and #4            ; message 6
  sta a:NOMAP
  lda #1
  sta f:CONVB
  jsr convert
: 
  A8
  lda #0
  sta f:CONVB
  rep #$30
  .a16
  ldx #$3e
: lda CSAVE,x
  sta f:$000700,x
  dex
  dex
  bpl :-
  lda #0
  tcd
  plb
  sep #$30
  .a8
  .i8
  ply
  plx
  sec
  xce
  jml [EXITV]
  .i16

; ---- PRG banking. BN/EN wanted, B/E mapped.
; The game's own helper at $0700 (LDA bank, JSR $0700: 400 times per picture) without COP.
; E mode, A = bank for $A5 and $4118 (castle: with bit 5 set). Returns through its RTS.
.macro FBHEAD ret
  .a8
  .i8
  sta $a5           ; (INC INTRAP was done before the jump)
  pea ret
  ora #0
  php
  pha
.endmacro
fb127:
  FBHEAD $0709
  ora #$20
  bra fbgo
fb63:
  FBHEAD $0707
fbgo:
  cmp BN
  beq @x
  sta BN
  stx SVX
  sty SVY
  clc
  xce
  rep #$30
  .a16
  .i16
  lda BN
  clc
  adc f:PTB
  tax
  A8
  lda f:PAIRTAB,x
  beq @miss
  sta CURB
  sta EXITV+2
  sta RTIV+2
  sta NMIV+2
  sta IRQV+2
  pha
  plb
  ldx BN
  stx B
@done:
  jmp trap_exit
@miss:
  jsr bankset
  bra @done
@x:
  jml [EXITV]
  .a8
  .i16
bankset:
  .a8
  .i16
  ldx BN
  cpx B
  bne @go
  ldy EN
  cpy E
  beq @r
@go:
  ldx EN
  cpx #1024
  bcs @miss
  lda f:ETAB,x      ; every copy of a fixed bank -> the one in this ROM
  bmi @miss
  A16
  and #$ff
  xba               ; index*2*256 = index*512
  sta f:PTB
  clc
  adc BN
  tax
  A8
  lda f:PAIRTAB,x
  beq @miss
  sta CURB
  sta EXITV+2
  sta RTIV+2
  sta NMIV+2
  sta IRQV+2
  pha
  plb
  ldx BN
  stx B
  ldx EN
  cpx E
  beq @r
  stx E
  ldx $fffa
  stx NMIV
  ldx $fffe
  stx IRQV
@r: rts
@miss:
  A16
  lda f:MISSC
  inc a
  sta f:MISSC
  lda BN
  sta f:MISSB
  lda EN
  sta f:MISSE
  A8
  rts

; ---- $6000 window
winset06:           ; first half of the number of the window bank
  .a8
  .i16
  lda #1
  sta f:WPEND
  bra winset1
winset:             ; ($4116: second half)
  .a8
  .i16
  lda #0
  sta f:WPEND
winset1:
  .a8
  .i16
  lda f:REG41+6
  bpl *+5
  jmp @ram
  xba
  lda f:REG41+$16
  A16
  ldx #0
: cmp f:WTAG,x
  bne *+5
  jmp @hit
  inx
  inx
  cpx #8
  bne :-
  asl
  tax
  lsr
  cpx #2048
  bcs @none
  pha
  lda f:WINMAP,x
  bne @load
  pla
@none:
.ifdef DEBUG        ; which one
  pha
  lda f:WMISS
  inc a
  sta f:WMISS
  and #$3f
  asl
  tax
  pla
  sta f:$41b300,x
.endif
  A8
  rts
@load:              ; SA-1 DMA copies the 8K bank into the next window block
  .a16
  pha
  lda f:WNEXT
  tax
  pla
  and #7            ; position in 8K units
  xba
  asl
  asl
  asl
  asl
  asl
  sta EA
  lda f:WNEXT
  tax
  lda 1,s
  phx
  asl
  tax
  lda f:WINMAP,x
  and #$7fff
  lsr
  lsr
  lsr
  clc
  adc #$c0
  sta EA+2          ; also clears VAL's low byte, unused here
  plx
  pla
  sta f:WTAG,x
  A8
  phb
  lda #0
  pha
  plb
  lda #$84
  sta $2230
  lda #$20
  sta $220b
  ldy EA
  sty $2232
  lda EA+2
  sta $2234
  ldy #$2000
  sty $2238
  txa
  asl
  asl
  asl
  asl
  clc
  adc #$40          ; block address high byte
  xba
  lda #0
  tay
  sty $2235
  stz $2237         ; start
: lda $2301
  and #$20
  beq :-
  lda #$20
  sta $220b
  stz $2230
  plb
  A16
  txa
  inc a
  inc a
  and #7
  sta f:WNEXT
@hit:
  txa
  lsr
  A8
  clc
  adc #2
  sta $2225
  rts
@ram:
  lda f:REG41+$16
  and #1
  sta $2225
  rts

; ====================================================================== I/O
; iow: EA = address, A = value.  ior: EA = address -> A
iow:
  .a8
  .i16
  sta VAL
  lda EA+1
  cmp #$48
  bcs @fp
  cmp #$41
  bne *+5
  jmp iow41
  bcs @l
  cmp #$40
  beq iow40
  cmp #$20
  bcc @ram
  jmp iow20
@ram:
  ldx EA
  lda VAL
  sta a:$0000,x
@r: rts
@l: cmp #$42          ; the unit of the three layers
  bne @r
  A16
  lda EA
  and #$3f
  tax
  A8
  lda VAL
  sta f:REG42,x
  rts
@fp:
  cmp #$60
  bcs @ram
iowfp:
  cmp #$50
  bcs @low
  A16               ; $4800-$4FFF = FPGA $1800
  lda EA
  clc
  adc #$2000
  tax
  A8
  bra @wr
@low:
  jsr fpwin
@wr:
  lda VAL
  cmp f:$410000,x
  beq :+
  sta f:$410000,x
rowmark:            ; X = address in $41:0000-6FFF
  A16
  txa
  lsr
  lsr
  lsr
  lsr
  lsr
  tax
  A8
  lda #1
  sta DIRTY
  sta f:ROWF,x
: rts
; X = EA, or EA+$1000 when $4115 maps the upper 4K of the FPGA RAM
fpwin:
  ldx EA
  lda f:REG41+$15
  lsr
  bcc :+
  A16
  txa
  clc
  adc #$1000
  tax
  A8
: rts

iow40:
  lda VAL
  ldx EA
  cpx #$4014
  bne *+5
  jmp oamdma
  cpx #$4016
  bne *+5
  jmp @joy
  cpx #$4018
  bcs @r
  ldy B             ; song drivers and data ($0100 up): already in the MSU track
  cpy #$0100
  bcs @song
  sta f:REG40-$4000,x
  lda #1
  sta f:APUFL-$4000,x
  jsr own
@r: rts
@song:
  lda #0
  jmp own
@joy:
  lsr
  bcc @jr
.ifdef AUTOPLAY     ; test builds: one recorded pad word per strobe
  A16
  lda f:$41b210
  tax
  inc a
  inc a
  sta f:$41b210
  lda f:$f60000,x
  sta EA
  ora #$00ff        ; a NES pad: the game detects SNES pads by these bits
  sta JOYSH
  A8
  lda EA
  lsr
  bcc :+
  ldy $74           ; Richter
  beq :+
  lda #50
  sta $74
: lda EA
  and #2
  beq :+
  lda $05e1         ; boss
  cmp #2
  bcc :+
  cmp #25
  bcs :+
  lda #1
  sta $05e1
: lda EA
  and #4
  beq :+
  lda E             ; no pause during the prologue
  cmp #$3f
  bne :+
  lda #$ef
  and JOYSH+1
  sta JOYSH+1
: lda EA
  and #8
  beq :+
  lda #$ed          ; end of the prologue: go on at $FFED like the game does
  sta 5,s
  lda #$ff
  sta 6,s
: rts
.endif
  ldy PADRAW
  sty JOYSH
@jr:
  rts

own:                ; A = who drives the channel now
  cpx #$4010
  bcs @x
  sta CHG
  A16
  txa
  and #$000c
  tax
  A8
  lda CHG
  sta f:OWN40,x
@x: rts

oamdma:
  phb
  cmp #$48
  bcs @fp
  xba
  lda #0
  A16
  tax
  ldy #OAMSH
  lda #255
  mvn #$00,#$41
  A8
  plb
  rts
@fp:
  clc
  adc #$20
  xba
  lda #0
  A16
  tax
  ldy #OAMSH
  lda #255
  mvn #$41,#$41
  A8
  plb
  rts

iow41:
  A16
  lda EA
  and #$ff
  tax
  asl
  tay
  A8
  lda VAL
  eor f:REG41,x
  sta CHG
  lda VAL
  sta f:REG41,x
  tyx
  jmp (w41tab,x)
w41_none: rts
w4118: sta BN
  jmp bankset
w4108: sta BN+1
  jmp bankset
w411e: sta EN
  jmp bankset
w410e: sta EN+1
  jmp bankset
w4151: lda #1
  sta SLEN
  rts
w4152: stz SLEN
  rts
w4180: ldx B
  stx SONGB
  inc TICKS
  ldx SONGPOS       ; the position of the song, 256 ticks each: the game waits for it
  inx
  stx SONGPOS
  rts
; the game's call to the song player: A = channels that an effect holds
music_tick:
  .a8
  .i16
  sta VAL
  ldx B
  stx SONGB
  inc TICKS
  ldx SONGPOS       ; the position of the song, 256 ticks each: the game waits for it
  inx
  stx SONGPOS
  ldx #0
: lda #0
  lsr VAL
  rol a
  sta f:OWN40,x
  inx
  inx
  inx
  inx
  cpx #16
  bne :-
  rts
; FPGA RAM port with auto-increment: how the castle writes its screens
w4110: sta f:FPA
  rts
w4111: and #$1f
  sta f:FPA+1
  rts
w4112:
  A16
  lda f:FPA
  tax
  A8
  lda VAL
  cmp f:$415000,x
  beq fpadv
  sta f:$415000,x
  A16
  txa
  ora #$8000        ; ($5000+x)/32, kept apart from the shift
  lsr
  lsr
  lsr
  lsr
  lsr
  tax
  A8
  lda #1
  sta DIRTY
  sta f:ROWF+$280-$400,x
fpadv:
  lda f:REG41+$11
  bpl @r
  jsr fpstep
  A16
  and #$ff
  clc
  adc f:FPA
  and #$1fff
  sta f:FPA
  A8
@r: rts
fpstep:             ; -> A = 1 or 32
  lda f:REG41+$11
  and #$40
  beq :+
  lda #32
  rts
: lda #1
  rts
w4114:              ; block fill: 4*A bytes, 0 = 1024
  jsr fpstep
  A16
  and #$ff
  sta EA
  lda VAL
  and #$ff
  bne :+
  lda #256
: asl
  asl
  tay
  lda f:FPA
  tax
  A8
  lda f:REG41+$13
  sta VAL
@l: lda VAL
  sta f:$415000,x
  A16
  txa
  clc
  adc EA
  and #$1fff
  tax
  A8
  dey
  bne @l
  A16
  txa
  sta f:FPA
  A8
pfull:              ; every page must be compared whole
  lda #1
  sta f:PFULL+$410000
  sta f:PFULL+$410002
  sta f:PFULL+$410004
  sta DIRTY
  rts
w4181: lda #1
  sta SONGF
  ldx #0
  stx SONGPOS
  rts
w41fe: sta VOICE
  lda #$d5
  sta VSTAT
  lda #1
  sta VREQ
  rts
w41chg:
  lda CHG
  bne wdirty
  rts
wdirty:
  lda #1
  sta DIRTY
  sta f:$410000|ATTRD
  rts

iow20:
  lda EA
  and #7
  asl
  A16
  and #$ff
  tax
  A8
  lda VAL
  jmp (w20tab,x)
w20tab: .addr w2000,w2001,w20n,w20n,w20n,w2005,w2006,w2007
w20n: rts
w2000:
  sta CTRL
  and #3
  asl
  asl
  sta VAL
  lda TREG+1
  and #$f3
  ora VAL
  sta TREG+1
  rts
w2001: sta MASK
  rts
w2005:
  lda WTOG
  bne @y
  inc WTOG
  lda VAL
  and #7
  sta f:$410000|XFINE
  lda VAL
  lsr
  lsr
  lsr
  sta VAL
  lda TREG
  and #$e0
  ora VAL
  sta TREG
  rts
@y: stz WTOG
  lda VAL
  and #7
  asl
  asl
  asl
  asl
  sta VAL+1
  lda TREG+1
  and #$0c
  ora VAL+1
  sta TREG+1
  lda VAL
  and #$c0
  asl
  rol
  rol
  ora TREG+1
  sta TREG+1
  lda VAL
  and #$38
  asl
  asl
  sta VAL
  lda TREG
  and #$1f
  ora VAL
  sta TREG
  rts
w2006:
  lda WTOG
  bne @lo
  inc WTOG
  lda VAL
  and #$3f
  sta TREG+1
  rts
@lo: stz WTOG
  lda VAL
  sta TREG
  A16
  lda TREG
  sta f:VREG
  A8
  rts
w2007:
  A16
  lda f:VREG
  and #$3fff
  tax
  lda CTRL
  and #4
  beq :+
  lda #31
: inc a
  clc
  adc f:VREG
  sta f:VREG
  A8
  cpx #$3f00
  bcs @pal
  cpx #$2000
  bcs *+5
  jmp @r
  ; name table through slot control
  A16
  txa
  and #$0c00
  xba
  lsr
  lsr
  tay               ; slot
  txa
  and #$03ff
  sta EA
  tyx
  A8
  lda f:REG41+$2a,x
  and #$c0
  cmp #$80
  beq @nfp
  lda f:REG41+$26,x
  and #1
  asl
  asl
  ora EA+1
  sta EA+1
  ldx EA
  lda VAL
  cmp f:$410000,x
  beq @r
  sta f:$410000,x
  jmp rowmark
@nfp:
  lda f:REG41+$26,x
  and #3
  asl
  asl
  ora EA+1
  sta EA+1
  ldx EA
  lda VAL
  cmp f:$415000,x
  beq @r
  sta f:$415000,x
  A16
  txa
  clc
  adc #$5000
  tax
  A8
  jmp rowmark
@pal:
  A16
  txa
  and #$1f
  tax
  A8
  lda VAL
  and #$3f
  sta f:NPAL,x
  txa
  and #3
  bne :+
  txa
  eor #$10
  A16
  and #$1f
  tax
  A8
  lda VAL
  and #$3f
  sta f:NPAL,x
: lda #1
  sta f:$410000|PALD
@r: rts

ior:
  .a8
  .i16
  lda EA+1
  cmp #$60
  bcs @mem
  cmp #$50
  bcs @fl
  cmp #$48
  bcs @fh
  cmp #$41
  beq @r41
  cmp #$42
  beq @r42
  cmp #$40
  beq @r40
  cmp #$20
  bcs @r20
@mem:
  ldx EA
  lda a:$0000,x
  rts
@fl: jsr fpwin
  lda f:$410000,x
  rts
@fh: ldx EA
  lda f:$412000,x
  rts
@r20:
  lda EA
  and #7
  cmp #2
  bne @z
  stz WTOG
  lda VBL
  stz VBL
  rts
@z: lda #0
  rts
@r42: lda #$4c        ; signature: the cartridge has the three layers
  rts
@r40:
  lda EA
  cmp #$16
  bne *+5
  jmp @joy
  cmp #$17
  beq @j2
  cmp #$18
  bcs @z
  lda #0
  rts
@j2: lda #$40
  rts
@joy:
  A16
  sec               ; a real pad gives ones after its last bit
  rol JOYSH
  A8
  lda #$40
  adc #0
  rts
@r41:
  A16
  lda EA
  and #$ff
  tax
  A8
  cpx #$fe
  beq @voice
  cpx #$10
  bcc :+
  cpx #$13
  bcc @fpp
:
  lda f:r41val,x
  bne :+
  lda f:REG41,x
  rts
: cmp #1            ; 1 stands for zero
  bne :+
  lda #0
: rts
@voice:
  lda VSTAT
  rts
@fpp:
  cpx #$11
  bcc @a0
  beq @a1
  A16
  lda f:FPA
  tax
  A8
  lda f:$415000,x
  pha
  jsr fpadv
  pla
  rts
@a0: lda f:FPA
  rts
@a1: lda f:REG41+$11
  and #$c0
  ora f:FPA+1
  rts

.include "sigs.inc"
.segment "CODE2"
.include "convert.s"
.segment "CODE"
.include "layers.s"
.include "native.s"
.include "tables.inc"

.segment "HEADER"
  .byte "SOTN NES SA1 DEMO    "
  .byte $23,$35,$0d,$07,$01,$33,$00
  .word $ffff,$0000
; The SA-1 core of the FXPAK/sd2snes (1.12) takes the vector of COP in E mode from $FFFC instead of $FFF4. So the reset
; vector leads to code that serves both: the SA-1 finds the stubs of the I-RAM at $0750, the S-CPU its own RAM.
; ENTRYPC ($E695 with v0.874): build.py keeps this byte free in every program bank (drum samples of the NES, its helpers live around it),
; so no program can be stopped there and sa1_nmi knows what it interrupted.
.segment "ENTRY"
entry:
  .a8
  .i8
  inc INTRAP
  jmp @who
  .res 2
@who:
  pha
  lda COPENT
  cmp #$ee
  bne @cold
  lda COPENT+3
  cmp #$5c
  bne @cold
  lda COPENT+6
  bne @cold
  jml f:cop_h+1
@cold:
  jml f:reset
.assert .loword(entry) = ENTRYPC, error
.segment "VECTORS"
  .word 0,0,.loword(COPENT),0,0,0,0,0
  .word 0,0,.loword(COPENT),0,0,0,.loword(entry),.loword(brk_h)
