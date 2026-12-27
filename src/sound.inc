; Sound, once per frame on the S-CPU.
;  music  : MSU-1 tracks recorded from the game's own drivers
;  effects: the game's 2A03 writes (REG40/APUFL/OWN40) played by four DSP voices
;  speech : BRR clips streamed from the MSU-1 data file into a ring in SPC RAM
w_sound:
  .a8
  .i16
  jsr w_music
  jsr w_poll
  jsr w_voice
  jsr w_poll
  jmp w_sfx

w_dsp:              ; DSP register X (low byte) = A
  sta $2142
  txa
  sta $2141
w_ack:
  inc W_SEQ
  lda W_SEQ
  sta $2140
: cmp $2140
  bne :-
  rts

; ---- music
w_music:
  lda $2002         ; MSU-1 present?
  cmp #'S'
  beq :+
  rts
:
  lda IR+TICKS
  cmp W_PTICK
  beq @still
  sta W_PTICK
  stz W_QUIET
  ldx IR+SONGB
  ldy #0
@f: lda songtab,y
  beq @have         ; not recorded: silence
  cmp IR+SONGB
  beq @have
  iny
  iny
  bra @f
@have:
  lda songtab+1,y
  tay
  lda IR+SONGF
  bne @start
  tya
  cmp W_TRK
  beq @vol
@start:
  stz IR+SONGF
  tya
  sta W_TRK
  sta $2004
  stz $2005
  lda #1
  sta W_WAIT
  bra @vol
@still:             ; the driver is not being called: the game is silent
  lda W_QUIET
  cmp #15
  bcs @vol
  inc W_QUIET
@vol:
  lda W_WAIT
  beq @p
  bit $2000         ; audio busy (bit 6)
  bvs @r
  stz W_WAIT
  lda $2000
  and #$08          ; track missing
  bne @r
  lda W_TRK
  beq :+
  lda #3            ; play, repeat
: sta $2007
@p: lda W_QUIET
  cmp #15
  lda #0
  bcs @set
  lda W_VON         ; the mapper ducks the music to 10/16 under speech
  beq :+
  lda #MSUVOL*10/16
  bra @set
: lda #MSUVOL
@set:
  sta $2006
@r: rts

songtab:            ; low byte of the driver bank ($01xx), track
  .byte $0a,1, $02,2, $16,3, 0,0

; ---- speech
w_voice:
  lda $2002         ; no MSU-1 (or no data file): no speech
  cmp #'S'
  beq :+
  stz IR+VREQ
  lda #$d4
  sta IR+VSTAT
  rts
:
  lda IR+VREQ
  beq @run
  stz IR+VREQ
  jsr w_vstop
  lda IR+VOICE
  bne :+
  rts
: rep #$20
  .a16
  and #$ff
  asl
  asl
  asl
  sta W_VT
  sep #$20
  .a8
  lda f:REG41+$fd
  and #1
  beq :+
  lda W_VT+1
  ora #8
  sta W_VT+1
: ldx W_VT
  stx $2000
  ldx #0
  stx $2002
  jsr w_mwait
  ldy #0
: lda $2001
  sta W_VT,y
  iny
  cpy #6
  bne :-
  ldx W_VT+4
  beq @none         ; no such clip
  stx W_VN
  ldx W_VT
  stx $2000
  ldx W_VT+2
  stx $2002
  jsr w_mwait
  ldx #0
  stx W_VW
  stx W_VP
  stx W_VP+2
  stx W_VI
  lda #1
  sta W_VON
  lda #$d5
  sta IR+VSTAT
  rts
@none:
  lda #$d4
  sta IR+VSTAT
  rts
@run:
  lda W_VON
  bne :+
  rts
: rep #$20
  .a16
  lda W_VW
  cmp #2
  bcc w_vfill
  bne @keyed
  sep #$20          ; two chunks are ready: start the voice
  .a8
  ldx #$5c
  lda #0
  jsr w_dsp
  lda $2143
  sta W_VL
  ldx #$4c
  lda #$10
  jsr w_dsp
  bra w_vfill
@keyed:
  .a16
  lda W_VP          ; 12000/16/18 chunks a second
  clc
  adc #45435
  sta W_VP
  bcc :+
  inc W_VP+2
: sep #$20
  .a8
  lda $2143
  cmp W_VL
  beq :+
  sta W_VL          ; the ring wrapped: exact position
  rep #$20
  .a16
  lda W_VI
  clc
  adc #56
  sta W_VI
  sta W_VP+2
  stz W_VP
: rep #$20
  .a16
  lda W_VP+2
  sec
  sbc W_VN
  bmi w_vfill
  beq w_vfill
  sep #$20
  .a8
w_vstop:
  .a8
  lda W_VON
  beq :+
  stz W_VON
  ldx #$5c
  lda #$10
  jsr w_dsp
: lda #$d4
  sta IR+VSTAT
  rts
w_vfill:
  rep #$20
  .a16
  lda W_VW
  sec
  sbc W_VP+2
  cmp #28
  sep #$20
  .a8
  bcc :+
  rts
: ldx W_VW          ; ring slot = chunk mod 56
  rep #$20
  .a16
  txa
@m: cmp #56
  bcc :+
  sbc #56
  bra @m
: sta W_VT
  sep #$20
  .a8
  sta $4202
  lda #162
  sta $4203
  nop
  nop
  nop
  nop
  rep #$20
  .a16
  lda $4216
  clc
  adc #$1000
  sta $2142
  sep #$20
  .a8
  lda #$ff
  sta $2141
  jsr w_ack
  lda #$fd          ; bulk transfer: 54 times three bytes
  sta $2141
  jsr w_ack
  ldx W_VW
  cpx W_VN
  bcs @zero
  ldy #51
  jsr @run3
  lda $2001         ; header of the last block of a chunk
  ldx W_VT
  cpx #55
  bne :+
  ora #3            ; end + loop
: sta $2141
  ldy #1
  jsr @two
  ldy #2
  jsr @run3
  bra @sent
@zero:              ; after the clip: silence
  ldy #54
@z: lda #0
  cpy #3
  bne :+
  ldx W_VT
  cpx #55
  bne :+
  lda #3
: sta $2141
  stz $2142
  stz $2143
  jsr w_ack
  dey
  bne @z
@sent:
  ldx W_VW
  inx
  stx W_VW
  rts
@run3:
  lda $2001
  sta $2141
@two:
  lda $2001
  sta $2142
  lda $2001
  sta $2143
  inc W_SEQ
  lda W_SEQ
  sta $2140
: cmp $2140
  bne :-
  dey
  bne @run3
  rts

w_mwait:            ; data seek
  ldx #0
: bit $2000
  bpl :+
  dex
  bne :-
: rts

; ---- effects
w_sfx:
  ldx #0            ; take the registers written since the last frame
: lda f:REG40,x
  sta W_R,x
  lda f:APUFL,x
  sta W_F,x
  lda #0
  sta f:APUFL,x
  inx
  cpx #16
  bne :-
  ldy #0
@ch:
  tyx               ; Y = channel*4
  lda W_F+3,x       ; 4003: length, envelope restart, period high
  beq @nolen
  lda W_R+3,x
  lsr
  lsr
  lsr
  phx
  rep #$20
  .a16
  and #$1f
  tax
  sep #$20
  .a8
  lda f:SPCLENT,x
  plx
  sta W_LEN,x
  lda #15
  sta W_ENV,x
  stz W_DIV,x
  stz W_SWD,x
@nolen:
  lda W_F+2,x
  ora W_F+3,x
  beq @sweep
  lda W_R+2,x
  sta W_PER,x
  lda W_R+3,x
  and #7
  sta W_PER+1,x
@sweep:
  cpy #8
  bcs @lenc
  jsr w_sweep
  jsr w_sweep
@lenc:
  lda W_R,x         ; length counter, 120 Hz, stopped by the halt bit
  bit #$20
  bne @env
  lda W_LEN,x
  beq @env
  dec a
  beq :+
  dec a
: sta W_LEN,x
@env:
  lda #4            ; envelope, 240 Hz
  sta W_VT
@e: lda W_DIV,x
  beq :+
  dec W_DIV,x
  bra @en
: lda W_R,x
  and #15
  sta W_DIV,x
  lda W_ENV,x
  beq @z
  dec W_ENV,x
  bra @en
@z: lda W_R,x
  and #$20
  beq @en
  lda #15
  sta W_ENV,x
@en:
  dec W_VT
  bne @e
  ; volume 0-15
  lda W_R,x
  bit #$10
  bne :+
  lda W_ENV,x
: and #15
  sta W_V
  tyx
  lda f:OWN40,x     ; 1 = the last writer was an effect, 0 = the song driver
  beq @mute
  lda W_LEN,x
  beq @mute
  cpy #8
  bne @ok
  lda W_R,x         ; triangle: linear counter as a gate
  and #$7f
  beq @mute
  bra @ok
@mute:
  stz W_V
@ok:
  phy
  cpy #12
  beq @noise
  rep #$20          ; pitch
  .a16
  lda W_PER,x
  and #$7ff
  cmp #8
  bcs :+
  sep #$20
  .a8
  stz W_V
  rep #$20
  .a16
: asl
  tax
  lda f:SPCPIT,x
  sta W_VT
  tya
  asl
  asl
  sta W_VT+2        ; DSP voice base
  ora #2
  tax
  sep #$20
  .a8
  lda W_VT
  jsr w_dsp
  inx
  lda W_VT+1
  jsr w_dsp
  ply
  phy
  cpy #8
  beq @tri
  tyx
  lda W_R,x         ; duty = waveform
  rol
  rol
  rol
  and #3
  pha
  lda W_VT+2
  ora #4
  jsr w_ax
  pla
  jsr w_dsp
  lda W_V
  jsr w_ax
  lda f:SPCPVOL,x
  bra @vset
@tri:
  lda W_V           ; 4008 has no volume
  lda #TRIVOL
  xba
  tyx
  lda f:OWN40,x
  beq :+
  lda W_LEN,x
  beq :+
  lda W_R,x
  and #$7f
  beq :+
  xba
  bra @vset
: lda #0
  bra @vset
@noise:
  lda #$30
  sta W_VT+2
  lda W_R+2,x
  and #15
  pha
  jsr w_ax
  lda f:SPCNRT,x
  ora #$20
  ldx #$6c
  jsr w_dsp
  pla
  asl
  asl
  asl
  asl
  ora W_V
  jsr w_ax
  lda f:SPCNVOL,x
@vset:
  sta W_V
  lda W_VT+2
  jsr w_ax
  lda W_V
  jsr w_dsp
  inx
  lda W_V
  jsr w_dsp
  ply
  iny
  iny
  iny
  iny
  phy
  jsr w_poll
  ply
  cpy #16
  beq :+
  jmp @ch
: rts

w_ax:               ; X = A
  sta W_AX
  stz W_AX+1
  ldx W_AX
  rts

w_sweep:            ; one 120 Hz sweep clock of pulse X
  .a8
  lda W_SWD,x
  beq @go
  dec W_SWD,x
  rts
@go:
  lda W_R+1,x
  lsr
  lsr
  lsr
  lsr
  and #7
  sta W_SWD,x
  lda W_R+1,x
  bpl @r
  and #7
  beq @r
  sta W_VT
  stz W_VT+1
  phy
  ldy W_VT
  rep #$20
  .a16
  lda W_PER,x
: lsr
  dey
  bne :-
  ply
  sta W_VT
  lda W_R+1,x
  and #8
  bne @neg
  lda W_PER,x
  clc
  adc W_VT
  cmp #$800
  bcc @st
  lda #0            ; overflow mutes the channel
  bra @st
@neg:
  lda W_PER,x
  sec
  sbc W_VT
@st:
  sta W_PER,x
  sep #$20
  .a8
@r: rts
