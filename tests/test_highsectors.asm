*************************************
* High-sector fixture tests         *
*************************************

	ICL	"common/testlib.inc"

HLEN	EQU	3*SECTOR_SIZE

start:
	JSR	t_begin

* --- Step 1: update high-sector file in place ---
	SETSTEP 1
	LDA	#<highname
	STA	T_NAME
	LDA	#>highname
	STA	T_NAME+1
	LDA	#12
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok

	; GETLEN = 3*SECTOR_SIZE
	LDX	#$10
	JSR	t_getlen
	JSR	t_check_ok
	LDA	T_POS
	SETEXP <HLEN
	JSR	t_check_a
	LDA	T_POS+1
	SETEXP >HLEN
	JSR	t_check_a
	LDA	T_POS+2
	SETEXP 0
	JSR	t_check_a

	; POINT 0, read 4
	JSR	set_pos0
	LDX	#$10
	JSR	t_point
	JSR	t_check_ok
	JSR	read4_check81_pos0

	; POINT SECTOR_SIZE, read 4
	JSR	set_pos_sec
	LDX	#$10
	JSR	t_point
	JSR	t_check_ok
	LDA	#<SECTOR_SIZE
	STA	T_TMP
	LDA	#>SECTOR_SIZE
	STA	T_TMP+1
	JSR	read4_check_pos_tmp

	; POINT 2*SECTOR_SIZE, read 4
	LDA	#<(2*SECTOR_SIZE)
	STA	T_POS
	LDA	#>(2*SECTOR_SIZE)
	STA	T_POS+1
	LDA	#0
	STA	T_POS+2
	LDX	#$10
	JSR	t_point
	JSR	t_check_ok
	LDA	#<(2*SECTOR_SIZE)
	STA	T_TMP
	LDA	#>(2*SECTOR_SIZE)
	STA	T_TMP+1
	JSR	read4_check_pos_tmp

	; POINT HLEN-4, read 4
	LDA	#<(HLEN-4)
	STA	T_POS
	LDA	#>(HLEN-4)
	STA	T_POS+1
	LDA	#0
	STA	T_POS+2
	LDX	#$10
	JSR	t_point
	JSR	t_check_ok
	LDA	#<(HLEN-4)
	STA	T_TMP
	LDA	#>(HLEN-4)
	STA	T_TMP+1
	JSR	read4_check_pos_tmp

	; POINT 8, write WXYZ
	LDA	#8
	STA	T_POS
	LDA	#0
	STA	T_POS+1
	STA	T_POS+2
	LDX	#$10
	JSR	t_point
	JSR	t_check_ok
	LDA	#<tail
	STA	T_BUF
	LDA	#>tail
	STA	T_BUF+1
	LDA	#4
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_write
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	CHECKPOINT

* --- Step 2: delete high-sector file, verify missing ---
	SETSTEP 2
	LDA	#<delname
	STA	T_NAME
	LDA	#>delname
	STA	T_NAME+1
	LDA	#33
	LDX	#$60
	JSR	t_xio_name
	JSR	t_check_ok
	LDA	#<delname
	STA	T_NAME
	LDA	#>delname
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	SETEXP FNTFND
	JSR	t_check_err
	CHECKPOINT

* --- Step 3: create AFTER.DAT ---
	SETSTEP 3
	LDA	#<aftername
	STA	T_NAME
	LDA	#>aftername
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDA	#83
	STA	T_SEED
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#<SECTOR_SIZE
	STA	T_LEN
	LDA	#>SECTOR_SIZE
	STA	T_LEN+1
	JSR	t_fill_pattern
	LDA	#<SECTOR_SIZE
	STA	T_LEN
	LDA	#>SECTOR_SIZE
	STA	T_LEN+1
	LDX	#$10
	JSR	t_write
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	CHECKPOINT

	JMP	t_pass

set_pos0:
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	RTS

set_pos_sec:
	LDA	#<SECTOR_SIZE
	STA	T_POS
	LDA	#>SECTOR_SIZE
	STA	T_POS+1
	LDA	#0
	STA	T_POS+2
	RTS

read4_check81_pos0:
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
	LDA	#<expbuf
	STA	T_BUF
	LDA	#>expbuf
	STA	T_BUF+1
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDA	#81
	STA	T_SEED
	LDA	#4
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_fill_pattern
	JMP	cmp_buf_exp4

read4_check_pos_tmp:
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
	LDA	T_TMP
	STA	T_POS
	LDA	T_TMP+1
	STA	T_POS+1
	LDA	#0
	STA	T_POS+2
	LDA	#<expbuf
	STA	T_BUF
	LDA	#>expbuf
	STA	T_BUF+1
	LDA	#81
	STA	T_SEED
	LDA	#4
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_fill_pattern
cmp_buf_exp4:
	LDA	#<expbuf
	STA	T_PTR1
	LDA	#>expbuf
	STA	T_PTR1+1
	LDA	#<buf
	STA	T_PTR2
	LDA	#>buf
	STA	T_PTR2+1
	LDA	#4
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JMP	t_check_mem

highname DTA	C'D1:HIGH.DAT',$9B
delname	DTA	C'D1:HIGHDEL.DAT',$9B
aftername DTA	C'D1:AFTER.DAT',$9B
tail	DTA	C'WXYZ'
buf	.ds	64
expbuf	.ds	64

	RUN	start
