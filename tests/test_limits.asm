*************************************
* Disk-full and recovery tests      *
*************************************

	ICL	"common/testlib.inc"

T_GOODPOS EQU	$9B	; 3 bytes
T_CNT	EQU	$9E

start:
	JSR	t_begin

* --- Step 1: append sectors to GROW.DAT until disk full ---
	SETSTEP 1
	LDA	#<growname
	STA	T_NAME
	LDA	#>growname
	STA	T_NAME+1
	LDA	#9
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok

	LDA	#<SECTOR_SIZE
	STA	T_POS
	LDA	#>SECTOR_SIZE
	STA	T_POS+1
	LDA	#0
	STA	T_POS+2
	LDA	#60
	STA	T_SEED
append_loop:
	LDA	T_POS
	STA	T_GOODPOS
	LDA	T_POS+1
	STA	T_GOODPOS+1
	LDA	T_POS+2
	STA	T_GOODPOS+2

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
	CPY	#DSKFLL
	BEQ	append_full
	JSR	t_check_ok
	JMP	append_loop

append_full:
	; failed write must not extend the file; restore expected length
	LDA	T_GOODPOS
	STA	T_POS
	LDA	T_GOODPOS+1
	STA	T_POS+1
	LDA	T_GOODPOS+2
	STA	T_POS+2
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	; verify GETLEN matches successful length
	LDA	#<growname
	STA	T_NAME
	LDA	#>growname
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDX	#$10
	JSR	t_getlen
	JSR	t_check_ok
	; compare with T_GOODPOS byte by byte
	LDA	T_POS
	CMP	T_GOODPOS
	BNE	bad_len
	LDA	T_POS+1
	CMP	T_GOODPOS+1
	BNE	bad_len
	LDA	T_POS+2
	CMP	T_GOODPOS+2
	BNE	bad_len
	JMP	len_ok
bad_len:
	LDA	T_POS
	JMP	t_fail
len_ok:
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	CHECKPOINT

* --- Step 2: delete filler and full file, disk is writable again ---
	SETSTEP 2
	LDA	#<fillname
	STA	T_NAME
	LDA	#>fillname
	STA	T_NAME+1
	LDA	#33
	LDX	#$60
	JSR	t_xio_name
	JSR	t_check_ok
	LDA	#<growname
	STA	T_NAME
	LDA	#>growname
	STA	T_NAME+1
	LDA	#33
	LDX	#$60
	JSR	t_xio_name
	JSR	t_check_ok
	CHECKPOINT

* --- Step 3: create AFTER.DAT (2 sectors) to verify space was freed ---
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
	LDA	#70
	STA	T_SEED
	LDA	#2
	STA	T_CNT
after_loop:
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
	DEC	T_CNT
	BNE	after_loop
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	CHECKPOINT

	JMP	t_pass

growname DTA	C'D1:GROW.DAT',$9B
fillname DTA	C'D1:FILL.DAT',$9B
aftername DTA	C'D1:AFTER.DAT',$9B
buf	.ds	256

	RUN	start
