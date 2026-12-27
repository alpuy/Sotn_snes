; Upload the SPC700 image ($F7:0000, loaded at $0200) with the IPL protocol,
; then set the DSP up through the running driver.
spc_boot:
  .a8
  .i16
  ldx #$bbaa
: cpx $2140
  bne :-
  ldx #$0200
  stx $2142
  lda #1
  sta $2141
  lda #$cc
  sta $2140
: cmp $2140
  bne :-
  ldx #0
@b: lda f:SPCIMG,x
  sta $2141
  txa
  sta $2140
: cmp $2140
  bne :-
  inx
  cpx #SPCLEN
  bne @b
  ldy #$0200
  sty $2142
  stz $2141
  inc a
  inc a
  sta $2140
: lda $2140
  cmp #$ee
  bne :-
  stz $2140
: lda $2140
  bne :-
  stz W_SEQ
  ldy #0
@d: lda dspinit,y
  bmi @done
  xba
  lda dspinit+1,y
  sta $2142
  xba
  sta $2141
  inc W_SEQ
  lda W_SEQ
  sta $2140
: cmp $2140
  bne :-
  iny
  iny
  bra @d
@done:
  rts

dspinit:            ; voices 0-1 pulse, 2 triangle, 3 noise, 4 speech stream
  .byte $5c,$ff, $6c,$20, $2c,0, $3c,0, $2d,0, $4d,0, $5d,3
  .byte $05,0,$15,0,$25,0,$35,0,$45,0
  .byte $07,$7f,$17,$7f,$27,$7f,$37,$7f,$47,$7f
  .byte $00,0,$01,0,$10,0,$11,0,$20,0,$21,0,$30,0,$31,0,$40,SPVOL,$41,SPVOL
  .byte $04,2,$14,2,$24,4,$34,0,$44,5
  .byte $02,0,$03,1,$12,0,$13,1,$22,0,$23,1,$32,0,$33,4,$42,0,$43,6
  .byte $3d,8, $0c,$7f, $1c,$7f, $5c,0, $4c,$0f, $ff
