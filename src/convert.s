; NES picture state -> SNES tile maps, sprites, palette. DBR=$41, D=$0700, A8 X16.
; Two parts: the sprites and the palette are final when the vblank handler of the game ends;
; the map is not, the game goes on writing it ahead of the beam.
convert1:
  .a8
  .i16
  lda z:<FRDY
  beq :+
  rts
: A16
  inc a:FRAMEC
  lda a:FRAMEC
  and #$ff
  bne *+5
  inc a:FRAMEC     ; low byte 0 means "not in use" in IUSE
.ifdef DEBUG
  lda a:FRAMEC
  sta f:$41b204
.endif
  lda #$ffff
  sta a:TQNV
  sta a:PART
  A8
  jsr key_setup
  jsr pxmode
  jsr sprites
  jmp palette

convert:
  .a8
  .i16
  lda z:<FRDY
  beq :+
  rts               ; last picture not shown yet
: lda a:PART
  bne :+
  jsr convert1
: A16
  stz a:PART
  lda #300
  sta z:BUDG
  A8
  ldx a:PALNZ
  beq @black
  lda z:<MASK
  and #$18
  bne :+
@black:
  A16
  lda #450          ; screen is black: more time per frame
  sta z:BUDG
  A8
: A16
  lda #$ffff        ; never more new cells than the two queues can take
  sta a:TQNV
  lda #16
  sta a:TQK
  jsr tqfree
  sta z:T0          ; 3/64: a tile takes 20 bytes at most
  asl
  adc z:T0
  lsr
  lsr
  lsr
  lsr
  lsr
  lsr
  jsr budmin
  lda z:<MQW
  sec
  sbc z:<MQR
  and #MQMASK
  lsr
  lsr
  sta z:T0
  lda #1020
  sec
  sbc z:T0
  jsr budmin
  A8
  jsr key_setup
  lda a:NOMAP
  beq @map
  ldx a:PALNZ       ; no map with this picture: BUSY stays as it is, a map that is half done must not be seen
  beq @hide
  lda z:<MASK
  and #$18
  bne :+
@hide:
  lda #1            ; and after a load in black it is out of date
  sta z:<BUSY
: jmp @clean
@map:
  stz z:<BUSY
  lda z:<DIRTY
  bne *+5
  jmp @clean
  stz z:<DIRTY
  A16
  stz z:P
@pg:
  A8
  ldx z:P
  cpx #4
  beq :+
  jsr covered
  bcc :+
  lda #1            ; the layers hide it all: later
  sta PFULL,x
  jmp @next
: jsr page_setup
  bcs @next
  ldx z:P
  cpx #4
  bne @scan
  lda f:REG41+$73   ; the split layer: only the rows that it shows
  cmp f:REG41+$72
  bcc @wrap         ; from Y0 to the bottom and from the top to Y1: every row
  cmp #240
  bcc :+
@wrap:
  lda #240
: clc
  adc #7
  jsr rowofs
  stx z:IEND
  A16
  lda f:REG41+$72
  cmp SPKEY
  beq :+
  sta SPKEY
  lda #1
  sta PFULL+4
: A8
  lda f:REG41+$73
  cmp f:REG41+$72
  lda #0
  bcc :+
  lda f:REG41+$72
: jsr rowofs
  cpx z:IEND
  bcs @next
  stx z:VICT        ; first row
  ldy a:RES0+4
  stx z:T0
  cpy z:T0
  bcs @scan
  stx a:RES0+4
@scan:
  A16
  stz z:ROWN
  A8
  jsr page_scan
  A16
  jsr rowflush
@next:
  A16
  lda z:P
  inc a
  inc a
  sta z:P
  cmp #6
  beq *+5
  jmp @pg
  ldx #$3e          ; the row flags are used up
: stz .loword(ROWF),x
  dex
  dex
  bpl :-
  ldx #$fe
: stz .loword(ROWF)+$280,x
  dex
  dex
  bpl :-
  A8
  stz a:ATTRD
@clean:
  .a8
  lda a:NOMAP       ; a load in black
  beq :+
  ldx a:PALNZ
  beq :++
: jsr layers
:
  ; scroll. Not when the scanline IRQ that sets it has not come: then the one of the last picture is nearer
  lda z:<SLEN
  beq :+
  lda f:REG41+$50
  cmp #200
  bcs :+
  lda a:LATESC      ; once: a game that never takes it must not stand still
  bne :+
  inc a:LATESC
  bra @noscr
: stz a:LATESC
  A16
  lda z:<TREG
  sta z:T1
  and #$1f
  asl
  asl
  asl
  sta z:T0
  lda z:T1
  and #$0400
  lsr
  lsr
  ora z:T0
  sta z:T0
  A8
  lda a:XFINE
  ora z:T0
  sta z:T0
  A16
  lda z:T0
  sta z:<OSCRX
  lda z:T1
  and #$03e0
  lsr
  lsr
  sta z:T0
  lda z:T1
  and #$7000
  xba
  lsr
  lsr
  lsr
  lsr
  ora z:T0
  sta z:<OSCRY
  A8
  jsr vertq
  bcc :+
  lda z:T1+1
  and #$08
  lsr
  lsr
  lsr
  ora #$02          ; bit 9: pages one above the other, bit 8: the lower one
  sta z:<OSCRY+1
:
@noscr:
  lda z:<MASK
  ldx a:PALNZ
  bne :+
  lda #0            ; all colours are black: blank the screen, the whole frame is good for uploads
: sta z:<OMASK
  stz z:<OSPLIT
  stz z:<OSPL0
  lda f:REG41+$20
  and #$10
  beq :+
  lda f:REG41+$72
  sta z:<OSPL0
  lda f:REG41+$73
  sta z:<OSPLIT
: lda #1
  sta z:<FRDY
  rts

covered:            ; carry set: between the layers of $4200 and the split layer nothing is seen of the background. Keeps X
  .a8
  lda f:LOON
  beq @n
  lda f:REG42
  bpl @n
  lda f:REG42+1
  cmp #9
  bcs @low
  lda f:REG42+2     ; from the top...
  cmp #232
  bcs @y
  lda f:REG41+$20
  and #$10
  beq @n
  lda f:REG42+2     ; ...to the split layer, and that to the bottom
  cmp f:REG41+$72
  bcc @n
  lda f:REG41+$72
  cmp f:REG41+$73
  bcs @n
  lda f:REG41+$73
  cmp #232
  rts
@low:
  lda f:REG41+$20
  and #$10
  beq @n
  lda f:REG41+$72
  cmp #9
  bcs @n
  lda f:REG41+$73
  cmp f:REG42+1
  bcc @n
  lda f:REG42+2
  cmp #232
@y: rts
@n: clc
  rts

budmin:             ; A = free entries, two per unit of BUDG
  .a16
  bpl :+
  lda #0
: lsr
  cmp z:BUDG
  bcs :+
  sta z:BUDG
: rts

rowidx:             ; A = address in bank $41 -> X = index in ROWF
  .a16
  lsr
  lsr
  lsr
  lsr
  lsr
  tax
  rts

rowofs:             ; A = line -> X = (line/8)*32
  .a8
  and #$f8
  A16
  and #$ff
  asl
  asl
  tax
  A8
  rts

; compact key bases for the 1K pattern slots
key_setup:
  .a8
  ldx #0
@l:
  lda f:REG41+$30,x
  xba
  lda f:REG41+$40,x
  A16
  pha
  phx
  pha
  txa
  asl
  tax
  pla
  sta RK,x
  lsr
  lsr
  tax
  A8
  jsr getidx
  xba               ; the high byte of A is anything: IUSE,x wrote FRAMEC up to 64K away
  lda #0
  xba
  tax
  lda a:FRAMEC
  sta IUSE,x        ; in use for the whole picture
  txa
  plx
  sta z:T0+1
  stz z:T0
  A16
  pla
  and #3
  asl
  asl
  asl
  asl
  asl
  asl
  ora z:T0
  pha
  txa
  asl
  tay
  pla
  sta SPK,y
  A8
  inx
  cpx #8
  bne @l
  ldy #0
  lda z:<CTRL
  and #$10
  beq :+
  ldy #8
: A16
  ldx #0
: lda SPK,y
  sta a:BGK,x
  lda RK,y
  cmp BGR,x
  beq :+
  sta BGR,x
  inc BGGEN
: iny
  iny
  inx
  inx
  cpx #8
  bne :--
  A8
  rts

; X = 4K graphics bank -> A = active index (0: not in this ROM). Keeps Y; X lost
undyn:              ; X = RBN - 1 : this bank has no index any more
  .a8
  cpx #$8000
  bcs :+
  stz DYN,x
  rts
: A16
  txa
  and #$ff
  tax
  A8
  stz DYN2,x
  rts

; the split layer has its own tiles in VRAM, so its banks have their own keys
getidx2:
  .a8
  cpx #CMAPN
  bcs none
  A16
  txa
  ora #$8000
  sta z:T0
  and #$ff
  tax
  lda DYN2,x
  and #$ff
  beq :+
  asl
  tax
  lda RBN,x
  dec a
  cmp z:T0
  beq @hit
: lda z:T0
  sta z:WANT
  and #$7fff
  asl
  tax
  lda f:CPOS,x
  A8
  beq none
  jmp newidx
@hit:
  A8
  txa
  lsr
  rts

getidx:
  .a8
  cpx #CMAPN
  bcs none
  lda DYN,x
  beq gi_new
  rts
none:
  .a8
  lda #0
  rts
gi_new:
  A16
  txa
  sta z:WANT
  asl
  tax
  lda f:CPOS,x
.ifdef DEBUG
  bne :+
  lda f:$41b202
  inc a
  sta f:$41b202
  and #$3f
  asl
  tax
  lda z:WANT
  sta f:$41b380,x
  lda #0
:
.endif
  A8
  beq none
newidx:
  .a8
  phy
  ldx INEXT
@l:                 ; oldest index that the pattern slots do not use now
  inx
  cpx #NIDX
  bcc :+
  ldx #1
: lda IUSE,x
  cmp a:FRAMEC
  beq @l
  stx INEXT
  stz IUSE,x
  A16
  stx z:VICT
  txa
  asl
  tay
  ldx RBN,y
  beq @fresh
  dex
  A8
  jsr undyn
  A16
  phy
  tya               ; forget the tiles of the old bank
  xba
  tax
  ldy #64
  lda #0
: sta f:TMAPT,x
  sta f:TMAPT+2,x
  sta f:TMAPT+4,x
  sta f:TMAPT+6,x
  txa
  clc
  adc #8
  tax
  lda #0
  dey
  bne :-
  lda 1,s
  xba
  lsr
  lsr
  tax
  ldy #16
: stz SMAP,x
  stz SMAP+2,x
  stz SMAP+4,x
  stz SMAP+6,x
  txa
  clc
  adc #8
  tax
  dey
  bne :-
  ply
@fresh:
  .a16
  lda z:WANT
  inc a
  sta RBN,y
  dec a
  asl
  tax
  lda f:CPOS,x      ; bank, high byte of the address
  pha
  xba
  sta RBB,y
  pla
  xba
  and #$ff00
  sta RBA,y
  ldx z:WANT
  bmi :+
  A8
  lda z:VICT
  sta DYN,x
  ply
  rts
: .a16
  txa
  and #$ff
  tax
  A8
  lda z:VICT
  sta DYN2,x
  ply
  rts

; page P/2: pointers. Carry set = nothing to show
vertq:              ; carry set: name table 1 = 0 and 2 is another one (pages one above the other)
  .a8
  lda f:REG41+$26
  cmp f:REG41+$27
  bne @no
  cmp f:REG41+$28
  bne @c
  lda f:REG41+$2c
  cmp f:REG41+$2a
  beq @no
@c:
  lda f:REG41+$2a
  cmp f:REG41+$2b
  bne @no
  sec
  rts
@no:
  clc
  rts

page_setup:
  .a8
  lda #$41
  sta z:PNT+2
  sta z:PEX+2
  sta z:PLN+2
  sta z:PLE+2
  ldx z:P
  A16
  lda f:pg_ln,x
  sta z:PLN
  lda f:pg_le,x
  sta z:PLE
  lda f:pg_sl,x
  sta z:SLTB
  stz z:POOL
  lda #$ffff
  sta z:CEX
  cpx #4
  bne :+
  lda #$0800
  sta z:POOL
:  lda f:pg_vr,x
  sta z:MAPV
  lda f:pg_en,x
  sta z:IEND
  cpx #4
  bne *+5
  jmp @split
  txa
  lsr
  tax
  beq :+
  A8
  jsr vertq
  bcc :+
  inx               ; the second one is below: slot 2
:
  A8
  lda f:REG41+$2a,x
  sta z:T0
  and #$c0
  cmp #$80
  beq @fp
  lda f:REG41+$26,x
  and #1
  asl
  asl
  xba
  lda #0
  A16
  sta z:PNT
  bra @ext
@fp:
  .a8
  lda f:REG41+$26,x
  and #3
  asl
  asl
  ora #$50
  xba
  lda #0
  A16
  sta z:PNT
@ext:
  A8
  lda z:T0
  and #3
  beq @noext
@ext2:
  lda z:T0
  and #$0c
  ora #$50
  xba
  lda #0
  A16
  sta z:PEX
  stz z:NOEXT
  lda f:REG41+$21
  and #$1f
  xba
  lsr
  lsr
  sta z:UPPER
  ora #$8000        ; mode key
  bra @mode
@noext:
  .a8
  lda z:P
  asl
  ora #$10
  xba
  lda #0
  A16
  sta z:PEX
  lda #1
  sta z:NOEXT
  lda BGGEN
  and #$7fff
@mode:
  .a16
  ldx z:P
  eor z:PNT
  cmp a:MODEK,x
  beq @same
  sta a:MODEK,x
  jsr @attr
  ; whole page must be rebuilt: make the remembered name table differ
  stz a:RES0,x
  ldy #0
: lda [PNT],y
  eor #$ffff
  sta [PLN],y
  iny
  iny
  cpy z:IEND
  bne :-
  A8
  clc
  rts
@attr:              ; the page is compared whole, with fresh attributes
  .a16
  ldx z:P
  lda #1
  sta PFULL,x
  lda z:NOEXT
  beq :+
  jsr attr_expand
: A16
  ldx z:P
  rts
@same:
  .a16
  lda z:NOEXT
  beq :+
  lda z:PNT
  jsr rowidx
  lda a:.loword(ROWF)+30,x
  beq :+
  jsr @attr
: A8
  clc
  rts
@split:
  .a16
  A8
  lda f:REG41+$20
  and #$10
  bne :+
  lda #1            ; hidden: its changes are not followed
  sta PFULL+4
  sec
  rts
: lda f:REG41+$2e
  and #3
  asl
  asl
  ora #$50
  xba
  lda #0
  A16
  sta z:PNT
  A8
  lda f:REG41+$2f
  sta z:T0
  jmp @ext2

pg_ln: .word LNT,LNT+$400,LNT+$800
pg_le: .word LEX,LEX+$400,LEX+$800
pg_sl: .word SLOTS,SLOTS+$800,SLOTS+$1000
pg_vr: .word $2000,$2400,$7c00
pg_en: .word 960,960,960

; attribute table -> one palette byte per cell
attr_expand:
  .a16
  ldy #0
@l:
  tya               ; attribute offset = 3C0 + (row/4)*8 + col/4
  lsr
  lsr
  and #7
  sta z:T0
  tya
  lsr
  lsr
  lsr
  lsr
  and #$38
  ora z:T0
  ora #$03c0
  phy
  tay
  A8
  lda [PNT],y
  ply
  sta z:T1
  tya
  and #2
  beq :+
  lsr z:T1
  lsr z:T1
: tya
  and #$40
  beq :+
  lsr z:T1
  lsr z:T1
  lsr z:T1
  lsr z:T1
: lda z:T1
  lsr
  ror
  ror
  and #$c0
  sta [PEX],y
  iny
  sta [PEX],y
  iny
  A16
  cpy z:IEND
  bne @l
  rts

page_scan:
  .a8
  ldx z:P
  lda PFULL,x
  bne @full
  ; only the rows with a flag. OI, OO = flag index of the two tables
  A16
  lda z:PNT
  jsr rowidx
  stx z:OI
  lda z:PEX
  jsr rowidx
  stx z:OO
  ldy #0
  lda z:P
  cmp #4
  bne @row
  ldy z:VICT
@row:
  tya
  jsr rowidx
  txa
  pha
  clc
  adc z:OI
  tax
  lda a:.loword(ROWF),x
  and #$ff
  sta z:KEY
  pla
  clc
  adc z:OO
  tax
  lda a:.loword(ROWF),x
  and #$ff
  ora z:KEY
  beq @skip
  lda #16
  sta z:SYY
@c:
  lda [PNT],y
  cmp [PLN],y
  bne @cd
  lda [PEX],y
  cmp [PLE],y
  bne @cd
@cn:
  iny
  iny
  dec z:SYY
  bne @c
@rn:
  cpy z:IEND
  bcc @row
  A8
  rts
@skip:
  .a16
  tya
  clc
  adc #32
  tay
  bra @rn
@cd:
  lda z:BUDG
  beq @st2
  dec z:BUDG
  A8
  jsr cell
  iny
  jsr cell
  dey
  A16
  bra @cn
@st2:
  jmp @stop
@full:
  .a8
  ldy a:RES0,x
  A16
@l:
  lda [PNT],y
  cmp [PLN],y
  bne @diff
  lda [PEX],y
  cmp [PLE],y
  bne @diff
@n:
  iny
  iny
  cpy z:IEND
  bne @l
  ldx z:P
  lda a:RES0,x
  beq :+
  stz a:RES0,x      ; it was resumed: look at the first part again
  A8
  lda #1
  sta z:<DIRTY
  rts
: .a16
  stz PFULL,x
  A8
  rts
@diff:
  .a16
  lda z:BUDG
  beq @stop
  dec z:BUDG
  A8
  jsr cell
  iny
  jsr cell
  dey
  A16
  bra @n
@stop:
  ldx z:P           ; continue here next frame
  lda #1
  sta PFULL,x
  tya
  sta a:RES0,x
  A8
  lda #1
  sta z:<BUSY
  sta z:<DIRTY
  rts

; one cell, Y = index. A8. Hot: up to 200 calls per picture
cell:
  .a8
  lda [PEX],y
  cmp [PLE],y
  bne @go
  lda [PNT],y
  cmp [PLN],y
  bne @go
  rts
@go:
  lda [PEX],y
  sta [PLE],y
  cmp z:CEX
  beq :+
@nx:
  jmp @newex
: cmp #$ff          ; (also what a new page starts with)
  beq @nx
@cached:
  lda [PNT],y
  sta [PLN],y
  sty z:IDX
  ldx z:NOEXT
  bne @ne
  A16
  and #$ff
  ora z:KEYH
@k:
  .a16
  sta z:KEY
  tya
  asl
  adc z:SLTB
  tay
  ; --- release the old tile
  lda a:$0000,y     ; the map word as it is in VRAM
  and #$03ff
  asl
  ora z:POOL
  tax
  dec REFS,x        ; (slots 0 and 1024 are never given out)
  lda z:KEY
  cmp #$0100
  bcc @blank
  asl
  tax
  lda f:TMAPT,x
  bne @have
  jsr alloc
@have:
  .a16
  tax
  inc REFS,x
  lsr
  and #$03ff
  ora z:CATT
  sta a:$0000,y
  ; --- one or two cells of a row go to VRAM alone, more as a whole row by DMA
  ldy z:IDX
  tya
  and #$ffe0
  cmp z:ROWI
  bne @newrow
@row:
  ldx z:ROWN
  inx
  stx z:ROWN
  cpx #3
  bcs :+
  sty CELL2
  dex
  bne :+
  sty CELL1
: A8
  rts
@blank:             ; graphics bank not in this ROM
  .a16
  lda #0
  bra @have
@newrow:
  .a16
  pha
  jsr rowflush
  pla
  sta z:ROWI
  ldy z:IDX
  bra @row
@ne:                ; no BG-Ext: the pattern slots give the bank
  .a8
  lsr
  lsr
  lsr
  lsr
  lsr
  and #6
  A16
  and #$ff
  tax
  lda [PNT],y
  and #$3f
  ora a:BGK,x
  bra @k
@newex:
  .a8
  sta z:CEX
  stz z:CEX+1
  A16
  lda z:CEX
  and #$c0
  asl
  asl
  asl
  asl
  sta z:CATT
  lda z:NOEXT
  bne @ex_done
  lda z:CEX
  and #$3f
  ora z:UPPER
  tax
  A8
  lda z:P
  cmp #4
  beq :+
  jsr getidx
  bra :++
: jsr getidx2
: sta z:KEYH+1
  stz z:KEYH
@ex_done:
  A8
  jmp @cached

; what changed in row ROWI -> entries for the S-CPU: VRAM address, map word; or
; VRAM address | $8000, address of the 32 map words in bank $41
rowflush:
  .a16
  lda z:ROWN
  beq @r
  stz z:ROWN
  ldx z:<MQW
  cmp #3
  bcs @row
  dec a
  beq @one
  ldy CELL2
  jsr @put
@one:
  ldy CELL1
  jsr @put
  bra @w
@row:
  lda z:ROWI
  ora #$8000
  clc
  adc z:MAPV
  sta f:MQ,x
  phx               ; its words are read when it is sent: once in the queue is enough
  lsr
  lsr
  lsr
  lsr
  lsr
  and #$ff
  tax
  A8
  lda a:.loword(ROWP),x
  bne @dup
  inc a:.loword(ROWP),x
  A16
  plx
  lda z:ROWI
  asl
  adc z:SLTB
  sta f:MQ+2,x
  txa
  clc
  adc #4
  and #MQMASK
  tax
@w:
  stx z:<MQW
@r:
  rts
@dup:
  A16
  plx
  rts
@put:
  tya
  clc
  adc z:MAPV
  sta f:MQ,x
  tya
  asl
  adc z:SLTB
  tay
  lda a:$0000,y
  sta f:MQ+2,x
  txa
  clc
  adc #4
  and #MQMASK
  tax
  rts

; KEY -> A = slot*2, queues the upload
alloc:
  .a16
  lda z:P
  cmp #4
  bne :+
  jmp alloc2
: lda #1023
  sta z:T0
  ldx a:THAND
@l:
  inx
  inx
  cpx #2048
  bcc :+
  ldx #2
: lda REFS,x
  beq @ok
  dec z:T0
  bne @l
  lda #0
  rts
@ok:
  stx a:THAND
  lda OWNER,x
  beq :+
  phx
  asl
  tax
  lda f:TMAPT,x     ; the entry may belong to a newer bank by now
  cmp 1,s
  bne @keep
  lda #0
  sta f:TMAPT,x
@keep:
  plx
: lda z:KEY
  sta OWNER,x
  phx
  asl
  tax
  lda 1,s
  sta f:TMAPT,x
  asl               ; vram = slot*8 words
  asl
  sta z:T1
  lda z:KEY
  jsr tq_put
  pla
  rts

; the same for the split layer: slots 1024-2047, VRAM $6000-$7FFF
alloc2:
  lda #LEND/2-1025
  sta z:T0
  ldx THAND2
@l:
  inx
  inx
  cpx #2050
  bcs :+
  ldx #2050
: cpx a:NLIM
  bcc :+
  ldx #2050
: lda REFS,x
  bne @nx2
  phx               ; and not of a layer
  txa
  lsr
  tax
  A8
  lda a:LSTAMP-1025,x
  cmp a:LGEN
  beq :+
  cmp a:LGOLD
: A16
  bne @okx
  plx
@nx2:
  dec z:T0
  bne @l
  lda a:NSTATE      ; a native room has taken its slots: it gives them back
  beq :+
  jsr n_free
  bra alloc2
:
  lda #0
  rts
@okx:
  plx
@ok:
  stx THAND2
  lda OWNER2-2048,x
  beq :+
  phx
  asl
  tax
  lda f:TMAPT,x
  cmp 1,s
  bne @keep
  lda #0
  sta f:TMAPT,x
@keep:
  plx
: lda z:KEY
  sta OWNER2-2048,x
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

; A = key, T1 = vram word address. The tile is copied to the ring; tiles that follow each
; other in VRAM share a run, so the S-CPU sends them with one DMA.
tq_put:
  .a16
  phy
  pha
  lda z:T1
  cmp a:TQNV
  bne @new
  ldx a:TQHD
  lda f:TQ+2,x
  cmp #256
  bcs @new
  ldy z:<TQW
  cpy #TQSIZE-36
  bcs @new
  adc a:TQK
  sta f:TQ+2,x
  bra @copy
@new:
  ldx z:<TQW
  cpx #TQSIZE-40
  bcc :+
  lda #0
  sta f:TQ+2,x
  tax
: stx a:TQHD
  lda z:T1
  sta f:TQ,x
  lda a:TQK
  sta f:TQ+2,x
  inx
  inx
  inx
  inx
  stx z:<TQW
@copy:
  lda 1,s
  xba
  and #$ff
  asl
  tax
  lda RBB,x
  and #$ff
  asl
  asl
  adc #.loword(mvtab)-$80*4-1
  tay
  pla
  and #$ff
  asl
  asl
  asl
  asl
  ora RBA,x
  tax
  phy               ; the RTS of @go goes to the stub, the one of the stub comes back
  lda z:<TQW
  clc
  adc #.loword(TQ)
  tay
  pla
  jsr @go
  lda a:TQK
  and #$20
  beq :+
.repeat 8,I         ; planes 2 and 3 of a sprite tile
  lda #0
  sta a:I*2,y
.endrepeat
  tya
  clc
  adc #16
  tay
  lda #8
: clc
  adc #8
  adc z:T1
  sta a:TQNV
  tya
  sec
  sbc #.loword(TQ)
  sta z:<TQW
  ply
  rts
@go:
  pha
  lda #15
  rts
mvtab:              ; block moves from each graphics bank
.repeat 128,I
  .byte $54,$41,$80+I,$60
.endrepeat

; A = free bytes of the ring
tqfree:
  .a16
  lda z:<TQR
  sec
  sbc z:<TQW
  beq :+
  bcs :++
: clc
  adc #TQSIZE
: sec
  sbc #80
  bcs :+
  lda #0
: rts

palette:
  .a8
  lda a:PALD
  bne :+
  rts
: stz a:PALD
  A16
  stz a:PALNZ
  ldy #0
@l:
  lda a:$0b80,y
  and #$3f
  asl
  tax
  lda f:nespal,x
  pha
  tya
  asl
  tax
  pla
  sta PALBUF,x
  tsb a:PALNZ
  iny
  cpy #32
  bne @l
  lda PXM
  and #3
  asl
  asl
  sta z:T0
  ldy #0
: tya
  lsr
  and #3
  ora z:T0
  tax
  lda f:pxmap,x
  and #$ff
  sta z:T1
  tya
  and #$18
  ora z:T1
  tax
  lda PALBUF+32,x
  sta PALALT,y
  iny
  iny
  cpy #32
  bne :-
  A8
  lda #1
  sta z:<OPALD
  rts
pxmap: .byte 0,2,4,6, 0,6,4,2, 0,6,4,6, 0,2,4,2

; $4176-$4178: colours of the sprite tiles by 1K pattern slot. One mode at a time.
pxmode:
  .a8
  ldx #0
  lda f:REG41+$76
  bpl @set
  and #$0c
  beq @slot
  lsr
  lsr
  A16
  and #3
  tax
  A8
  lda f:pxrep,x
  xba
  lda f:pxrep,x
  tax
  bra @set
@slot:
  lda f:REG41+$78
  xba
  lda f:REG41+$77
  tax
@set:
  A16
  stx z:T1
  ldx #0
@l:
  lda z:T1
  and #3
  beq :+
  cmp PXM
  beq @same
  sta PXM
  A8
  lda #1
  sta a:PALD
  A16
@same:
  lda #8
: sta SPM,x
  lsr z:T1
  lsr z:T1
  inx
  inx
  cpx #16
  bne @l
  A8
  rts
pxrep: .byte $00,$55,$aa,$ff

sprites:
  .a8
  A16
  lda #32
  sta a:TQK
  stz z:OI
  stz z:OO
@l:
  ldx z:OI
  lda OAMSH,x
  and #$ff
  cmp #$ef
  bcc :+
  jmp @next
: sec
  sbc #7
  sta z:SYY
  lda OAMSH+2,x     ; attr, x
  sta z:SXX
  and #$c0
  sta z:SATT
  lda z:SXX
  and #3
  asl
  ora z:SATT
  sta z:SATT
  lda z:SXX
  and #$20
  beq :+
  lda #$10
  bra :++
: lda #$20
: ora z:SATT
  sta z:SATT
  lda OAMSH+1,x
  and #$ff
  sta z:NTV
  lda z:<CTRL
  and #$20
  bne @tall
  ; 8x8
  lda z:<CTRL
  and #$08
  sta z:T0
  lda z:NTV
  bra @key
@tall:
  lda z:NTV
  and #1
  asl
  asl
  asl
  sta z:T0
  lda z:NTV
  and #$fe
@key:
  pha
  lsr
  lsr
  lsr
  lsr
  lsr
  and #6
  ora z:T0
  tax
  pla
  and #$3f
  ora SPK,x
  sta z:KEY
  lda SPM,x
  tsb z:SATT
  lda z:KEY
  cmp #$0100
  bcs :+
  jmp @next
: lsr
  tax
  lda SMAP,x
  and #$ff
  bne @have
  jsr oalloc
@have:
  tax
  lda a:FRAMEC
  sta z:T0
  A8
  sta STAMP,x
  A16
  txa
  asl
  sta z:SLOT        ; first 8x8 of the pair
  lda z:<CTRL
  and #$20
  bne @two
  lda z:KEY
  and #1
  ora z:SLOT
  jsr oput
  bra @next
@two:
  lda z:SATT
  and #$80
  beq @up
  lda z:SLOT
  inc a
  jsr oput
  lda z:SYY
  clc
  adc #8
  sta z:SYY
  lda z:SLOT
  jsr oput
  bra @next
@up:
  lda z:SLOT
  jsr oput
  lda z:SYY
  clc
  adc #8
  sta z:SYY
  lda z:SLOT
  inc a
  jsr oput
@next:
  lda z:OI
  clc
  adc #4
  sta z:OI
  cmp #256
  beq :+
  jmp @l
: lda z:OO
@fill:
  cmp #512
  beq @done
  tax
  lda #$f000
  sta OAMBUF,x
  stz OAMBUF+2,x
  txa
  clc
  adc #4
  bra @fill
@done:
  A8
  rts
oput:               ; A = tile number
  .a16
  pha
  ldx z:OO
  A8
  lda z:SXX+1
  sta OAMBUF,x
  lda z:SYY
  sta OAMBUF+1,x
  A16
  pla
  A8
  sta OAMBUF+2,x
  xba
  ora z:SATT
  sta OAMBUF+3,x
  A16
  txa
  clc
  adc #4
  sta z:OO
  rts

oalloc:             ; KEY -> A = pair slot
  .a16
  jsr tqfree
  cmp #80
  bcs :+
  lda #0            ; no room: the next picture brings it
  rts
:
  lda #255
  sta z:T1
  ldx a:OHAND
  A8
@l:
  inx
  cpx #256
  bcc :+
  ldx #1
: lda STAMP,x
  cmp a:FRAMEC
  beq @no           ; in use now
  ldy z:T1
  beq @ok           ; went round once: accept anything not in use
  inc a
  cmp a:FRAMEC
  bne @ok           ; else it was shown in the previous picture
@no:
  ldy z:T1
  beq @l
  dey
  sty z:T1
  bra @l
@ok:
  A16
  stx a:OHAND
  txa
  asl
  tay
  lda SOWN,y
  beq :+
  phx
  tax
  A8
  lda SMAP,x
  cmp 1,s
  bne *+5
  stz SMAP,x
  A16
  plx
: lda z:KEY
  lsr
  sta SOWN,y
  tay
  txa
  A8
  sta SMAP,y
  A16
  phx
  asl
  asl
  asl
  asl
  asl
  clc
  adc #$4000
  sta z:T1
  lda z:KEY
  and #$fffe
  pha
  jsr tq_put
  lda z:T1
  clc
  adc #16
  sta z:T1
  pla
  inc a
  jsr tq_put
  pla
  rts
