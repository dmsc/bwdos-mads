*************************************
* File size/map-chain tests         *
*************************************

	ICL	"common/testlib.inc"

MAPCAP	EQU	SECTOR_SIZE/2-2
KEEPLEN	EQU	MAPCAP*SECTOR_SIZE
BIGLEN	EQU	KEEPLEN+8

T_REM	EQU	$96	; 2 bytes
T_PATLEN EQU	$98	; 2 bytes

start:
	JSR	t_begin

* --- Step 1: write KEEP.DAT exactly one full map sector ---
	SETSTEP 1
	LDA	#<keepname
	STA	T_NAME
	LDA	#>keepname
	STA	T_NAME+1
	LDA	#<KEEPLEN
	STA	T_PATLEN
	LDA	#>KEEPLEN
	STA	T_PATLEN+1
	LDA	#11
	STA	T_SEED
	JSR	t_create_pattern_file
	CHECKPOINT

* --- Step 2: write BIG.DAT, one byte past map capacity ---
	SETSTEP 2
	LDA	#<bigname
	STA	T_NAME
	LDA	#>bigname
	STA	T_NAME+1
	LDA	#<BIGLEN
	STA	T_PATLEN
	LDA	#>BIGLEN
	STA	T_PATLEN+1
	LDA	#9
	STA	T_SEED
	JSR	t_create_pattern_file
	CHECKPOINT

* --- Step 3: verify GETLEN and reads crossing map boundary/EOF ---
	SETSTEP 3
	LDA	#<bigname
	STA	T_NAME
	LDA	#>bigname
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDX	#$10
	JSR	t_getlen
	JSR	t_check_ok
	LDA	T_POS
	SETEXP <BIGLEN
	JSR	t_check_a
	LDA	T_POS+1
	SETEXP >BIGLEN
	JSR	t_check_a
	LDA	T_POS+2
	SETEXP 0
	JSR	t_check_a

	; POINT to KEEPLEN-4 (crosses map boundary)
	LDA	#<(KEEPLEN-4)
	STA	T_POS
	LDA	#>(KEEPLEN-4)
	STA	T_POS+1
	LDA	#0
	STA	T_POS+2
	LDX	#$10
	JSR	t_point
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

	; expected 8 bytes at KEEPLEN-4
	LDA	#<(KEEPLEN-4)
	STA	T_POS
	LDA	#>(KEEPLEN-4)
	STA	T_POS+1
	LDA	#0
	STA	T_POS+2
	LDA	#<expbuf
	STA	T_BUF
	LDA	#>expbuf
	STA	T_BUF+1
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
	JSR	t_check_mem

	; read last 4 bytes at EOF-4
	LDA	#<(BIGLEN-4)
	STA	T_POS
	LDA	#>(BIGLEN-4)
	STA	T_POS+1
	LDA	#0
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

	LDA	#<(BIGLEN-4)
	STA	T_POS
	LDA	#>(BIGLEN-4)
	STA	T_POS+1
	LDA	#0
	STA	T_POS+2
	LDA	#<expbuf
	STA	T_BUF
	LDA	#>expbuf
	STA	T_BUF+1
	LDA	#4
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
	LDA	#4
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_check_mem
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	CHECKPOINT

* --- Step 4: truncate BIG.DAT, then delete it ---
	SETSTEP 4
	LDA	#<bigname
	STA	T_NAME
	LDA	#>bigname
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	CHECKPOINT

	LDA	#<bigname
	STA	T_NAME
	LDA	#>bigname
	STA	T_NAME+1
	SETSTEP 5
	LDA	#33
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok
	CHECKPOINT

	JMP	t_pass

; Create a file with pattern bytes: T_NAME name, T_PATLEN length, T_SEED seed
t_create_pattern_file:
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDA	T_PATLEN
	STA	T_REM
	LDA	T_PATLEN+1
	STA	T_REM+1
t_cpf_loop:
	LDA	T_REM
	ORA	T_REM+1
	BEQ	t_cpf_close
	LDA	T_REM+1
	BNE	t_cpf_full
	LDA	T_REM
	CMP	#128
	BCS	t_cpf_full
	STA	T_CHUNK
	JMP	t_cpf_do
t_cpf_full:
	LDA	#128
	STA	T_CHUNK
t_cpf_do:
	LDA	T_CHUNK
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	JSR	t_fill_pattern
	LDA	T_CHUNK
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_write
	JSR	t_check_ok
	; T_REM -= T_CHUNK
	LDA	T_REM
	SEC
	SBC	T_CHUNK
	STA	T_REM
	LDA	T_REM+1
	SBC	#0
	STA	T_REM+1
	JMP	t_cpf_loop
t_cpf_close:
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	RTS

keepname DTA	C'D1:KEEP.DAT',$9B
bigname	DTA	C'D1:BIG.DAT',$9B
buf	.ds	128
expbuf	.ds	128

	RUN	start
