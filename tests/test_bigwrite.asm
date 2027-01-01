*************************************
* 64K boundary file-write test      *
*************************************

	ICL	"common/testlib.inc"

V_OUTER	EQU	$9B
V_INNER	EQU	$9C

start:
	JSR	t_begin
	LDA	#<big_name
	STA	T_NAME
	LDA	#>big_name
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok

	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDA	#$33
	STA	T_SEED
	LDA	#2
	STA	V_OUTER
outer:
	LDA	#0
	STA	V_INNER
inner:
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
	LDX	#$10
	JSR	t_write
	JSR	t_check_ok
	DEC	V_INNER
	BNE	inner
	DEC	V_OUTER
	BNE	outer

	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	JMP	t_pass

big_name DTA	C'D1:BIGF.DAT',$9B
buf	.ds	128

	RUN	start
