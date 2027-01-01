*************************************
* Multiple disk tests (D1..D4)      *
*************************************

	ICL	"common/testlib.inc"

T_ROFF	EQU	$9B	; 2 bytes
T_RCNT	EQU	$9D
T_UNIT	EQU	$9E

start:
	JSR	t_begin

* --- Step 1: write OUT.DAT on D1..D4 simultaneously, interleaved ---
	SETSTEP 1
	; open four write channels
	LDA	#<d1out
	STA	T_NAME
	LDA	#>d1out
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<d2out
	STA	T_NAME
	LDA	#>d2out
	STA	T_NAME+1
	LDA	#8
	LDX	#$20
	JSR	t_open
	JSR	t_check_ok
	LDA	#<d3out
	STA	T_NAME
	LDA	#>d3out
	STA	T_NAME+1
	LDA	#8
	LDX	#$30
	JSR	t_open
	JSR	t_check_ok
	LDA	#<d4out
	STA	T_NAME
	LDA	#>d4out
	STA	T_NAME+1
	LDA	#8
	LDX	#$40
	JSR	t_open
	JSR	t_check_ok

	; 3 rounds of 128 bytes per disk, interleaved across drives
	LDA	#0
	STA	T_ROFF
	STA	T_ROFF+1
	LDA	#3
	STA	T_RCNT
write_round_loop:
	; D1
	LDA	T_ROFF
	STA	T_POS
	LDA	T_ROFF+1
	STA	T_POS+1
	LDA	#0
	STA	T_POS+2
	LDA	#51
	STA	T_SEED
	LDX	#$10
	JSR	t_write_chunk128
	; D2
	LDA	T_ROFF
	STA	T_POS
	LDA	T_ROFF+1
	STA	T_POS+1
	LDA	#0
	STA	T_POS+2
	LDA	#52
	STA	T_SEED
	LDX	#$20
	JSR	t_write_chunk128
	; D3
	LDA	T_ROFF
	STA	T_POS
	LDA	T_ROFF+1
	STA	T_POS+1
	LDA	#0
	STA	T_POS+2
	LDA	#53
	STA	T_SEED
	LDX	#$30
	JSR	t_write_chunk128
	; D4
	LDA	T_ROFF
	STA	T_POS
	LDA	T_ROFF+1
	STA	T_POS+1
	LDA	#0
	STA	T_POS+2
	LDA	#54
	STA	T_SEED
	LDX	#$40
	JSR	t_write_chunk128

	LDA	T_ROFF
	CLC
	ADC	#128
	STA	T_ROFF
	LDA	T_ROFF+1
	ADC	#0
	STA	T_ROFF+1
	DEC	T_RCNT
	BNE	write_round_loop

	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	LDX	#$20
	JSR	t_close
	JSR	t_check_ok
	LDX	#$30
	JSR	t_close
	JSR	t_check_ok
	LDX	#$40
	JSR	t_close
	JSR	t_check_ok
	CHECKPOINT

* --- Step 2: concurrent reads from all disks, same names, per-drive cwd ---
	SETSTEP 2
	; open read on all 4 OUT.DAT
	LDA	#<d1out
	STA	T_NAME
	LDA	#>d1out
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<d2out
	STA	T_NAME
	LDA	#>d2out
	STA	T_NAME+1
	LDA	#4
	LDX	#$20
	JSR	t_open
	JSR	t_check_ok
	LDA	#<d3out
	STA	T_NAME
	LDA	#>d3out
	STA	T_NAME+1
	LDA	#4
	LDX	#$30
	JSR	t_open
	JSR	t_check_ok
	LDA	#<d4out
	STA	T_NAME
	LDA	#>d4out
	STA	T_NAME+1
	LDA	#4
	LDX	#$40
	JSR	t_open
	JSR	t_check_ok

	; read 16 bytes from each and compare independent seeds
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#16
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDA	#51
	STA	T_SEED
	LDA	#16
	JSR	t_cmp_buf_pattern

	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#16
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$20
	JSR	t_read
	JSR	t_check_ok
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDA	#52
	STA	T_SEED
	LDA	#16
	JSR	t_cmp_buf_pattern

	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#16
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$30
	JSR	t_read
	JSR	t_check_ok
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDA	#53
	STA	T_SEED
	LDA	#16
	JSR	t_cmp_buf_pattern

	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#16
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$40
	JSR	t_read
	JSR	t_check_ok
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDA	#54
	STA	T_SEED
	LDA	#16
	JSR	t_cmp_buf_pattern

	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	LDX	#$20
	JSR	t_close
	JSR	t_check_ok
	LDX	#$30
	JSR	t_close
	JSR	t_check_ok
	LDX	#$40
	JSR	t_close
	JSR	t_check_ok

	; same PRE.DAT name on D2/D3/D4 with distinct contents
	LDA	#<d2pre
	STA	T_NAME
	LDA	#>d2pre
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<d3pre
	STA	T_NAME
	LDA	#>d3pre
	STA	T_NAME+1
	LDA	#4
	LDX	#$20
	JSR	t_open
	JSR	t_check_ok
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#8
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDA	#21
	STA	T_SEED
	LDA	#8
	JSR	t_cmp_buf_pattern
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#8
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$20
	JSR	t_read
	JSR	t_check_ok
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDA	#31
	STA	T_SEED
	LDA	#8
	JSR	t_cmp_buf_pattern
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	LDX	#$20
	JSR	t_close
	JSR	t_check_ok

	; per-drive cwd on D2 and D4
	LDA	#<d2dir
	STA	T_NAME
	LDA	#>d2dir
	STA	T_NAME+1
	LDA	#44
	LDX	#$60
	JSR	t_xio_name
	JSR	t_check_ok
	LDA	#<d4dir
	STA	T_NAME
	LDA	#>d4dir
	STA	T_NAME+1
	LDA	#44
	LDX	#$60
	JSR	t_xio_name
	JSR	t_check_ok

	; open relative files after CD
	LDA	#<d2file
	STA	T_NAME
	LDA	#>d2file
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#6
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok
	LDA	#<d2data
	STA	T_PTR1
	LDA	#>d2data
	STA	T_PTR1+1
	LDA	#<buf
	STA	T_PTR2
	LDA	#>buf
	STA	T_PTR2+1
	LDA	#6
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_check_mem
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	LDA	#<d4file
	STA	T_NAME
	LDA	#>d4file
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#6
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok
	LDA	#<d4data
	STA	T_PTR1
	LDA	#>d4data
	STA	T_PTR1+1
	LDA	#<buf
	STA	T_PTR2
	LDA	#>buf
	STA	T_PTR2+1
	LDA	#6
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_check_mem
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	; D1 still has root cwd: open D1:OUT.DAT
	LDA	#<d1out
	STA	T_NAME
	LDA	#>d1out
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	; CD D2/D4 back to root
	LDA	#<d2root
	STA	T_NAME
	LDA	#>d2root
	STA	T_NAME+1
	LDA	#44
	LDX	#$60
	JSR	t_xio_name
	JSR	t_check_ok
	LDA	#<d4root
	STA	T_NAME
	LDA	#>d4root
	STA	T_NAME+1
	LDA	#44
	LDX	#$60
	JSR	t_xio_name
	JSR	t_check_ok
	CHECKPOINT

* --- Step 3: delete on D3 only; other disks unaffected ---
	SETSTEP 3
	LDA	#<d3pre
	STA	T_NAME
	LDA	#>d3pre
	STA	T_NAME+1
	LDA	#33
	LDX	#$60
	JSR	t_xio_name
	JSR	t_check_ok

	; D3 PRE missing
	LDA	#<d3pre
	STA	T_NAME
	LDA	#>d3pre
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	SETEXP FNTFND
	JSR	t_check_err

	; D2 PRE still exists and reads
	LDA	#<d2pre
	STA	T_NAME
	LDA	#>d2pre
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#8
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDA	#21
	STA	T_SEED
	LDA	#8
	JSR	t_cmp_buf_pattern
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	CHECKPOINT

* --- Step 4: SIO status per unit and missing drive timeout ---
	SETSTEP 4
	LDA	#1
	JSR	t_sio_status
	SETEXP 1
	JSR	t_check_err
	LDA	$2EA
	SETEXP $10
	JSR	t_check_a

	LDA	#2
	JSR	t_sio_status
	SETEXP 1
	JSR	t_check_err
	LDA	$2EA
	SETEXP $30
	JSR	t_check_a

	LDA	#3
	JSR	t_sio_status
	SETEXP 1
	JSR	t_check_err
	LDA	$2EA
	SETEXP $10
	JSR	t_check_a

	LDA	#4
	JSR	t_sio_status
	SETEXP 1
	JSR	t_check_err
	LDA	$2EA
	SETEXP $30
	JSR	t_check_a

	; missing D5 returns timeout 0x8A
	LDA	#5
	JSR	t_sio_status
	SETEXP $8A
	JSR	t_check_err
	CHECKPOINT

	JMP	t_pass

; Write 128 bytes of pattern to channel X at T_POS/T_SEED
t_write_chunk128:
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#128
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_fill_pattern
	LDA	#128
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_write
	JMP	t_check_ok

; Compare T_LEN bytes at buf with pattern at T_POS/T_SEED; A = length
t_cmp_buf_pattern:
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDA	T_LEN
	STA	T_CHUNK
	LDA	#<expbuf
	STA	T_BUF
	LDA	#>expbuf
	STA	T_BUF+1
	JSR	t_fill_pattern
	LDA	T_CHUNK
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDA	#<expbuf
	STA	T_PTR1
	LDA	#>expbuf
	STA	T_PTR1+1
	LDA	#<buf
	STA	T_PTR2
	LDA	#>buf
	STA	T_PTR2+1
	JMP	t_check_mem

; SIO status request for unit A; returns Y=SIO status, fills $2EA..$2ED
t_sio_status:
	STA	T_TMP2
	LDA	#$31
	STA	$300
	LDA	T_TMP2
	STA	$301
	LDA	#$53
	STA	$302
	LDA	#$40
	STA	$303
	LDA	#$EA
	STA	$304
	LDA	#$02
	STA	$305
	LDA	#$0F
	STA	$306
	LDA	#$04
	STA	$308
	LDA	#$00
	STA	$309
	LDA	#$00
	STA	$30A
	STA	$30B
	JSR	$E459
	RTS

d1out	DTA	C'D1:OUT.DAT',$9B
d2out	DTA	C'D2:OUT.DAT',$9B
d3out	DTA	C'D3:OUT.DAT',$9B
d4out	DTA	C'D4:OUT.DAT',$9B
d2pre	DTA	C'D2:PRE.DAT',$9B
d3pre	DTA	C'D3:PRE.DAT',$9B
d2dir	DTA	C'D2:DDIR',$9B
d4dir	DTA	C'D4:D4DIR',$9B
d2file	DTA	C'D2:DFILE.DAT',$9B
d4file	DTA	C'D4:SUB.DAT',$9B
d2root	DTA	C'D2:>',$9B
d4root	DTA	C'D4:>',$9B
d2data	DTA	C'D2DATA'
d4data	DTA	C'D4DATA'
buf	.ds	128
expbuf	.ds	128

	RUN	start
