; Rooms whose three layers are drawn in the way of the SNES. tools/native.py stores their maps and tiles ready for VRAM; the S-CPU copies
; them from the ROM once (w_native) and after that a picture only needs the scroll. The state is written complete in every picture
; and nothing depends on the picture before. Any layer that is not in the directory: the general way (layers.s).
; Directory, bank $F7: words. Scenes (0 = end) -> slot limit * 2, 16 colours (index in PALBUF) of palettes 4-7, 3 lists of families.
; Family: flags, map, blocks, base job, then n and n pairs (tiles, job); n = 0: tiles; n = $8000: tiles, mask, jobs by page of the scroll.
; Job: chunks of length, address, bank, VRAM address; length 0 = end.
; DBR=$41, D=$0700, X16. The scratch of the layers is free here.
NLY     = LS             ; layer * 2
NSI     = LN             ; scene: place in the directory, record
NSC     = LNR
NK0     = LC0            ; flags, map, blocks, tiles
NK1     = LC1
NK2     = LR0
NK3     = LR1
NB      = $f70000
.segment "CODE2"

n_layers:           ; carry set: done, LOACC tells what to show
  .a16
  lda a:NBAN
  bne @no
  jsr n_try
  bcs @yes
  lda a:NSTATE
  beq @no
  jsr n_free
  stz a:NBAN
@no:
  clc
  rts
@yes:
  lda a:NSTATE
  beq @enter
  ldx z:NSC
  cpx a:NSCN
  beq :+
  jsr n_free
  stz a:NBAN
  bra @enter
: cmp #3
  beq @on
  cmp #2
  beq @drain
  lda PFULL+4       ; the split layer has moved to other slots?
  beq :+
  dec a:NCNT
  bne @wait
: lda z:<TQW
  ora #1
  sta a:NWAITQ
  lda #2
  sta a:NSTATE
  bra @wait
@enter:
  jsr n_evict
@wait:
  sec
  rts
@drain:             ; what was queued for the old layers must be over: nothing after it goes to their place
  lda a:NWAITQ
  jsr n_sent
  bcc @wait
  lda #3
  sta a:NSTATE
@on:
  ldx #10
: lda a:NTMP,x
  sta a:NWANT,x
  dex
  dex
  bpl :-
  lda z:NSC         ; palettes 4-7: the colours of now, one of them black
  tax
  ldy #0
: phx
  lda f:NB+2,x
  tax
  lda a:PALBUF,x
  sta a:NPALX,y
  plx
  inx
  inx
  iny
  iny
  cpy #32
  bne :-
  ldx #4
@l:
  stx z:LI
  lda a:NWANT,x
  beq @n
  cmp a:NDONE,x
  bne @hid
  lda a:NWANT+6,x
  beq :+
  lda a:NDONE+6,x
  beq @hid
: lda f:l_bit,x
  tsb a:LOACC
@hid:
  txa
  asl
  asl
  asl
  sta z:LR
  jsr l_need
@n: ldx z:LI
  dex
  dex
  bpl @l
  sec
  rts

n_sent:             ; A = a place in TQ | 1. Carry set: the S-CPU has gone past it
  .a16
  dec a
  sta z:T0
  lda z:<TQR
  cmp z:T0
  lda #0
  rol
  sta z:T1
  lda z:<TQW
  cmp z:T0
  lda #0
  rol
  eor #1
  clc
  adc z:T1
  tay
  lda z:<TQW
  cmp z:<TQR
  tya
  bcs :+
  dec a
: cmp #1
  rts

n_try:              ; carry set: every layer that is on has a family in one scene. NTMP = the jobs, NSC = the scene
  .a16
  stz z:NSI
@scene:
  ldx z:NSI
  lda f:NDIR,x
  bne :+
  clc
  rts
: sta z:NSC
  stz z:NLY
@layer:
  ldx z:NLY
  stz a:NTMP,x
  stz a:NTMP+6,x
  txa
  asl
  asl
  asl
  tay
  lda a:.loword(REG42)+$10,y
  bit #$80
  bne :+
  jmp @ok
: and #$3f
  sta z:NK0
  lda a:.loword(REG42)+$11,y
  sta z:NK1
  lda a:.loword(REG42)+$13,y
  sta z:NK2
  lda a:.loword(REG42)+$15,y
  sta z:NK3
  lda z:NSC
  clc
  adc z:NLY
  tax
  lda f:NB+34,x
  tax
@fam:
  lda f:NB,x
  bne *+5
  jmp @noscene
  phx
  tax
  lda f:NB,x
  cmp z:NK0
  bne @nofam
  lda f:NB+2,x
  cmp z:NK1
  bne @nofam
  lda f:NB+4,x
  cmp z:NK2
  bne @nofam
  lda f:NB+6,x
  ldy z:NLY
  sta a:NTMP,y
  lda f:NB+8,x
  beq @one
  bmi @page
  tay               ; a list of tile sets
@t: lda f:NB+10,x
  cmp z:NK3
  beq @found
  inx
  inx
  inx
  inx
  dey
  bne @t
@nofam:
  plx
  inx
  inx
  bra @fam
@found:
  lda f:NB+12,x
  bra @var
@one:
  lda f:NB+10,x
  cmp z:NK3
  bne @nofam
  plx
  bra @ok
@page:              ; the middle of the picture tells the page
  lda f:NB+10,x
  cmp z:NK3
  bne @nofam
  lda z:NLY
  asl
  asl
  asl
  tay
  lda a:.loword(REG42)+$19,y
  clc
  adc #160
  xba
  asl
  and f:NB+12,x
  sta z:NK3
  txa
  clc
  adc z:NK3
  tax
  lda f:NB+14,x
@var:
  ldy z:NLY
  sta a:NTMP+6,y
  plx
@ok:
  lda z:NLY
  inc a
  inc a
  sta z:NLY
  cmp #6
  beq :+
  jmp @layer
: sec
  rts
@noscene:
  inc z:NSI
  inc z:NSI
  jmp @scene

n_free:             ; the slots go back
  .a16
  stz a:NSTATE
  lda #1
  sta a:NBAN        ; (n_layers clears it when it was not for lack of room)
  lda #LEND
  sta a:NLIM
  ldx #4            ; the maps of the general way are lost
: stz a:LVAL,x
  stz a:LWAIT,x
  dex
  dex
  bpl :-
  rts

n_evict:            ; the split layer has to leave the slots of the room
  .a16
  A8
  jsr l_off
  lda a:LGEN
  sta a:LGOLD
  A16
  ldx z:NSC
  stx a:NSCN
  lda f:NB,x
  sta a:NLIM
  lsr
  sec
  sbc #1024
  sta z:T0
  ldx #2046
@c:
  lda a:SLOTS+$1000,x
  and #$3ff
  cmp z:T0
  bcc @n
  asl
  ora #$800
  tay
  lda REFS,y
  dec a
  sta REFS,y
  stz a:SLOTS+$1000,x
  phx               ; the cell is drawn again: what it held is made wrong
  txa
  lsr
  tax
  A8
  lda a:LEX+$800,x
  eor #$ff
  sta a:LEX+$800,x
  A16
  plx
@n:
  dex
  dex
  bpl @c
  ldx a:NLIM
@o:
  lda a:OWNER2-2048,x
  beq :++
  stz a:OWNER2-2048,x
  phx
  asl
  tax
  lda f:TMAPT,x
  cmp 1,s
  bne :+
  lda #0
  sta f:TMAPT,x
: plx
: inx
  inx
  cpx #LEND
  bcc @o
  lda #1
  sta PFULL+4
  sta a:NSTATE
  lda #4
  sta a:NCNT
  A8
  lda #1
  sta z:<DIRTY
  A16
  rts
.segment "CODE"
