*************************************
* Concurrent IOCB/channel tests     *
*************************************

	ICL	"common/testlib.inc"

T_SAVEX	EQU	$9B
T_I	EQU	$9C

start:
	JSR	t_begin

* --- Step 1: open 4 channels: two reads, one write, one append ---
	SETSTEP 1
	; ch1 read R1.DAT
	LDA	#<r1name
	STA	T_NAME
	LDA	#>r1name
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok

	; ch2 read R2.DAT
	LDA	#<r2name
	STA	T_NAME
	LDA	#>r2name
	STA	T_NAME+1
	LDA	#4
	LDX	#$20
	JSR	t_open
	JSR	t_check_ok

	; ch3 write OUT1.DAT
	LDA	#<out1name
	STA	T_NAME
	LDA	#>out1name
	STA	T_NAME+1
	LDA	#8
	LDX	#$30
	JSR	t_open
	JSR	t_check_ok

	; ch4 append APP.DAT
	LDA	#<appname
	STA	T_NAME
	LDA	#>appname
	STA	T_NAME+1
	LDA	#9
	LDX	#$40
	JSR	t_open
	JSR	t_check_ok

	; read 8 bytes from ch1 (R1 offset 0..7)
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
	JSR	t_expect_pattern_buf_seed1_pos0_8

	; read 16 bytes from ch2 (R2 offset 0..15)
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
	LDX	#1
	LDY	#0
	LDA	#16
	JSR	t_compare_pattern_buf

	; write 32 bytes to ch3 in two interleaved 16-byte parts
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDA	#4
	STA	T_SEED
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#16
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_fill_pattern
	LDA	#16
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$30
	JSR	t_write
	JSR	t_check_ok

	; read next 8 from ch1 (R1 offset 8..15)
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
	LDX	#0
	LDY	#8
	LDA	#8
	JSR	t_compare_pattern_buf

	; read next 8 from ch2 (R2 offset 16..23)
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
	LDX	#2
	LDY	#16
	LDA	#8
	JSR	t_compare_pattern_buf

	; write second 16 bytes to ch3 at position 16
	LDA	#16
	STA	T_POS
	LDA	#0
	STA	T_POS+1
	STA	T_POS+2
	LDA	#4
	STA	T_SEED
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#16
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_fill_pattern
	LDA	#16
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$30
	JSR	t_write
	JSR	t_check_ok

	; append TAIL to ch4
	LDA	#<tail
	STA	T_BUF
	LDA	#>tail
	STA	T_BUF+1
	LDA	#4
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$40
	JSR	t_write
	JSR	t_check_ok

	; check NOTE on ch1/ch2 are independent
	LDX	#$10
	JSR	t_note
	JSR	t_check_ok
	LDA	T_POS
	SETEXP 16
	JSR	t_check_a
	LDX	#$20
	JSR	t_note
	JSR	t_check_ok
	LDA	T_POS
	SETEXP 24
	JSR	t_check_a

	; close all four channels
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

* --- Step 2: directory channels alongside file read/write channels ---
	SETSTEP 2
	; ch5 open root dir raw mode ($1C)
	LDA	#<rootdir
	STA	T_NAME
	LDA	#>rootdir
	STA	T_NAME+1
	LDA	#$1C
	LDX	#$60
	JSR	t_open
	JSR	t_check_ok
	; ch6 open DIRA raw via direct-subdirectory mode (+32)
	LDA	#<dira_name
	STA	T_NAME
	LDA	#>dira_name
	STA	T_NAME+1
	LDA	#$2C
	LDX	#$70
	JSR	t_open
	JSR	t_check_ok
	; ch1 read R1, ch3 write OUT2
	LDA	#<r1name
	STA	T_NAME
	LDA	#>r1name
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<out2name
	STA	T_NAME
	LDA	#>out2name
	STA	T_NAME+1
	LDA	#8
	LDX	#$30
	JSR	t_open
	JSR	t_check_ok

	; default raw-directory position is 23 (after the pseudo-entry):
	; read the first root entry (DOS) on ch5
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#23
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$60
	JSR	t_read
	JSR	t_check_ok
	LDA	buf
	SETEXP $28
	JSR	t_check_a
	LDA	buf+6
	SETEXP 'D'
	JSR	t_check_a
	LDA	buf+7
	SETEXP 'O'
	JSR	t_check_a
	LDA	buf+8
	SETEXP 'S'
	JSR	t_check_a

	; first DIRA entry DA.DAT on ch6 while ch5/ch1/ch3 open
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#23
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$70
	JSR	t_read
	JSR	t_check_ok
	LDA	buf
	SETEXP $08
	JSR	t_check_a
	LDA	buf+6
	SETEXP 'D'
	JSR	t_check_a
	LDA	buf+7
	SETEXP 'A'
	JSR	t_check_a
	LDA	buf+8
	SETEXP ' '
	JSR	t_check_a
	LDA	buf+14
	SETEXP 'D'
	JSR	t_check_a
	LDA	buf+15
	SETEXP 'A'
	JSR	t_check_a
	LDA	buf+16
	SETEXP 'T'
	JSR	t_check_a

	; read next root entry (STARTUP.BAT) on ch5
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#23
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$60
	JSR	t_read
	JSR	t_check_ok
	LDA	buf
	SETEXP $08
	JSR	t_check_a
	LDA	buf+6
	SETEXP 'S'
	JSR	t_check_a
	LDA	buf+7
	SETEXP 'T'
	JSR	t_check_a
	LDA	buf+8
	SETEXP 'A'
	JSR	t_check_a

	; POINT ch6 back to 0 and read DIRA pseudo-entry
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDX	#$70
	JSR	t_point
	JSR	t_check_ok
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#23
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$70
	JSR	t_read
	JSR	t_check_ok
	LDA	buf
	SETEXP $28
	JSR	t_check_a
	LDA	buf+6
	SETEXP 'D'
	JSR	t_check_a
	LDA	buf+7
	SETEXP 'I'
	JSR	t_check_a
	LDA	buf+8
	SETEXP 'R'
	JSR	t_check_a
	LDA	buf+9
	SETEXP 'A'
	JSR	t_check_a

	; read 4 bytes from ch1 R1 (offset 0..3) and write 8 bytes OUT2
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#4
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok
	LDX	#3
	LDY	#0
	LDA	#4
	JSR	t_compare_pattern_buf

	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDA	#7
	STA	T_SEED
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#8
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_fill_pattern
	LDA	#8
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$30
	JSR	t_write
	JSR	t_check_ok

	; close all channels
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	LDX	#$30
	JSR	t_close
	JSR	t_check_ok
	LDX	#$60
	JSR	t_close
	JSR	t_check_ok
	LDX	#$70
	JSR	t_close
	JSR	t_check_ok
	CHECKPOINT

* --- Step 3: two read channels on same file ---
	SETSTEP 3
	LDA	#<sname
	STA	T_NAME
	LDA	#>sname
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#4
	LDX	#$20
	JSR	t_open
	JSR	t_check_ok

	; read 4 from ch1 and ch2
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#4
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok
	LDX	#4
	LDY	#0
	LDA	#4
	JSR	t_compare_pattern_buf
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#4
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$20
	JSR	t_read
	JSR	t_check_ok
	LDX	#4
	LDY	#0
	LDA	#4
	JSR	t_compare_pattern_buf

	; POINT ch1 to 10, read 4, then read 4 from ch2 (still at 4)
	LDA	#10
	STA	T_POS
	LDA	#0
	STA	T_POS+1
	STA	T_POS+2
	LDX	#$10
	JSR	t_point
	JSR	t_check_ok
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#4
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok
	LDX	#4
	LDY	#10
	LDA	#4
	JSR	t_compare_pattern_buf
	LDX	#$10
	JSR	t_note
	JSR	t_check_ok
	LDA	T_POS
	SETEXP 14
	JSR	t_check_a

	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#4
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$20
	JSR	t_read
	JSR	t_check_ok
	LDX	#4
	LDY	#4
	LDA	#4
	JSR	t_compare_pattern_buf
	LDX	#$20
	JSR	t_note
	JSR	t_check_ok
	LDA	T_POS
	SETEXP 8
	JSR	t_check_a

	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	LDX	#$20
	JSR	t_close
	JSR	t_check_ok
	CHECKPOINT

* --- Step 4: FCB limit -> TMOF, close one, reopen ---
	SETSTEP 4
	LDA	#<m0name
	STA	T_NAME
	LDA	#>m0name
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<m1name
	STA	T_NAME
	LDA	#>m1name
	STA	T_NAME+1
	LDA	#4
	LDX	#$20
	JSR	t_open
	JSR	t_check_ok
	LDA	#<m2name
	STA	T_NAME
	LDA	#>m2name
	STA	T_NAME+1
	LDA	#4
	LDX	#$30
	JSR	t_open
	JSR	t_check_ok
	LDA	#<m3name
	STA	T_NAME
	LDA	#>m3name
	STA	T_NAME+1
	LDA	#4
	LDX	#$40
	JSR	t_open
	JSR	t_check_ok

	; fifth open must fail TMOF (one FCB is used by STARTUP.BAT)
	LDA	#<m4name
	STA	T_NAME
	LDA	#>m4name
	STA	T_NAME+1
	LDA	#4
	LDX	#$60
	JSR	t_open
	SETEXP TMOF
	JSR	t_check_err

	; close ch3, then M4 open succeeds and reads its bytes
	LDX	#$30
	JSR	t_close
	JSR	t_check_ok
	LDA	#<m4name
	STA	T_NAME
	LDA	#>m4name
	STA	T_NAME+1
	LDA	#4
	LDX	#$60
	JSR	t_open
	JSR	t_check_ok
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#5
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$60
	JSR	t_read
	JSR	t_check_ok
	LDA	#<m4data
	STA	T_PTR1
	LDA	#>m4data
	STA	T_PTR1+1
	LDA	#<buf
	STA	T_PTR2
	LDA	#>buf
	STA	T_PTR2+1
	LDA	#5
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_check_mem

	; close all remaining channels
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	LDX	#$20
	JSR	t_close
	JSR	t_check_ok
	LDX	#$40
	JSR	t_close
	JSR	t_check_ok
	LDX	#$60
	JSR	t_close
	JSR	t_check_ok
	CHECKPOINT

	JMP	t_pass

; Compare buffer at buf with pattern at seed table entry X, offset Y, len A
; seeds by X: 1->1, 2->2, 3->1, 4->8
; Actually X encodes a seed selection for this test:
;   0 -> seed 1, 1 -> seed 2, 2 -> seed 1, 3 -> seed 1, 4 -> seed 8
; Better: table of (seed) indexed by X.
t_compare_pattern_buf:
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	STY	T_POS
	LDA	#0
	STA	T_POS+1
	STA	T_POS+2
	LDA	seed_table,X
	STA	T_SEED
	LDA	#<expbuf
	STA	T_BUF
	LDA	#>expbuf
	STA	T_BUF+1
	; save length to restore after fill
	LDA	T_LEN
	STA	T_CHUNK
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

; Specialized helper used in step1: compare buf with seed1, pos0, len8
t_expect_pattern_buf_seed1_pos0_8:
	LDA	#<expbuf
	STA	T_BUF
	LDA	#>expbuf
	STA	T_BUF+1
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDA	#1
	STA	T_SEED
	LDA	#8
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_fill_pattern
	LDA	#<expbuf
	STA	T_PTR1
	LDA	#>expbuf
	STA	T_PTR1+1
	LDA	#<buf
	STA	T_PTR2
	LDA	#>buf
	STA	T_PTR2+1
	LDA	#8
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JMP	t_check_mem

seed_table DTA	1,2,2,1,8,0


r1name	DTA	C'D1:R1.DAT',$9B
r2name	DTA	C'D1:R2.DAT',$9B
out1name DTA	C'D1:OUT1.DAT',$9B
out2name DTA	C'D1:OUT2.DAT',$9B
appname	DTA	C'D1:APP.DAT',$9B
sname	DTA	C'D1:SAME.DAT',$9B
rootdir	DTA	C'D1:',$9B
dira_name DTA	C'D1:DIRA',$9B
m0name	DTA	C'D1:M0.DAT',$9B
m1name	DTA	C'D1:M1.DAT',$9B
m2name	DTA	C'D1:M2.DAT',$9B
m3name	DTA	C'D1:M3.DAT',$9B
m4name	DTA	C'D1:M4.DAT',$9B
m5name	DTA	C'D1:M5.DAT',$9B
tail	DTA	C'TAIL'
m4data	DTA	C'FILE4'
buf	.ds	64
expbuf	.ds	64

	RUN	start
