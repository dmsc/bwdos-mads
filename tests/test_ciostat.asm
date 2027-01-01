*************************************
* CIO STATUS / internal XIO 41 test *
*************************************

	ICL	"common/testlib.inc"

start:
	JSR	t_begin

* --- Step 1: CIO STATUS on closed channel with existing file ---
	SETSTEP 1
	LDA	#$FF
	STA	ICHID+$20
	LDA	#13
	STA	ICCOM+$20
	LDA	#<f1name
	STA	ICBAL+$20
	LDA	#>f1name
	STA	ICBAH+$20
	LDA	#0
	STA	ICBLL+$20
	STA	ICBLH+$20
	STA	ICAX1+$20
	STA	ICAX2+$20
	LDX	#$20
	JSR	CIOV
	SETEXP	1
	JSR	t_check_err
	; soft-status must leave IOCB closed and set ICSTA=1
	LDA	ICHID+$20
	SETEXP	$FF
	JSR	t_check_a
	LDA	ICSTA+$20
	SETEXP	1
	JSR	t_check_a

	; file must still be readable with original contents
	LDA	#<f1name
	STA	T_NAME
	LDA	#>f1name
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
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
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok
	LDA	#<f1data
	STA	T_PTR1
	LDA	#>f1data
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
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

* --- Step 2: CIO STATUS on closed channel with missing file ---
	SETSTEP 2
	LDA	#$FF
	STA	ICHID+$20
	LDA	#13
	STA	ICCOM+$20
	LDA	#<missing
	STA	ICBAL+$20
	LDA	#>missing
	STA	ICBAH+$20
	LDA	#0
	STA	ICBLL+$20
	STA	ICBLH+$20
	STA	ICAX1+$20
	STA	ICAX2+$20
	LDX	#$20
	JSR	CIOV
	SETEXP	FNTFND
	JSR	t_check_err
	LDA	ICHID+$20
	SETEXP	$FF
	JSR	t_check_a

* --- Step 3: CIO STATUS on already-open channel -> PRVOPN ---
	SETSTEP 3
	LDA	#<f1name
	STA	T_NAME
	LDA	#>f1name
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#13
	STA	ICCOM+$10
	LDX	#$10
	JSR	CIOV
	SETEXP	129		; PRVOPN
	JSR	t_check_err
	; channel must remain usable/closable
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

* --- Step 4: direct CIO/XIO 41 command is not user-accessible -> DINVCM ---
	SETSTEP 4
	LDA	#$FF
	STA	ICHID+$20
	LDA	#41
	STA	ICCOM+$20
	LDA	#<f1name
	STA	ICBAL+$20
	LDA	#>f1name
	STA	ICBAH+$20
	LDA	#4
	STA	ICAX1+$20
	LDA	#0
	STA	ICAX2+$20
	STA	ICBLL+$20
	STA	ICBLH+$20
	LDX	#$20
	JSR	CIOV
	SETEXP	DINVCM
	JSR	t_check_err
	LDA	ICHID+$20
	SETEXP	$FF
	JSR	t_check_a

	JMP	t_pass

f1name	DTA	C'D1:F1.DAT',$9B
missing	DTA	C'D1:NOPE.DAT',$9B
f1data	DTA	C'HELLO'
buf	.ds	16

	RUN	start
