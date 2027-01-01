*************************************
* Invalid / DOS 2.x disk format test *
*************************************

	ICL	"common/testlib.inc"

start:
	JSR	t_begin

	; D2: unformatted disk -> DSKFMT on OPEN
	SETSTEP	1
	LDA	#<d2name
	STA	T_NAME
	LDA	#>d2name
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	SETEXP	DSKFMT
	JSR	t_check_err

	; D3: DOS 2.0 formatted disk -> DSKFMT
	SETSTEP	2
	LDA	#<d3name
	STA	T_NAME
	LDA	#>d3name
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	SETEXP	DSKFMT
	JSR	t_check_err

	; D4: DOS 2.5 formatted disk -> DSKFMT
	SETSTEP	3
	LDA	#<d4name
	STA	T_NAME
	LDA	#>d4name
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	SETEXP	DSKFMT
	JSR	t_check_err

	; D8: SpartaDOS 1.x format version ($11) -> DSKFMT via version check
	SETSTEP	4
	LDA	#<d8name
	STA	T_NAME
	LDA	#>d8name
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	SETEXP	DSKFMT
	JSR	t_check_err

	; normal D1 access still works after format errors
	SETSTEP	5
	LDA	#<aftername
	STA	T_NAME
	LDA	#>aftername
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<afterdata
	STA	T_BUF
	LDA	#>afterdata
	STA	T_BUF+1
	LDA	#2
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_write
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	JMP	t_pass

d2name	DTA	C'D2:FILE.DAT',$9B
d3name	DTA	C'D3:FILE.DAT',$9B
d4name	DTA	C'D4:FILE.DAT',$9B
d8name	DTA	C'D8:FILE.DAT',$9B
aftername DTA	C'D1:AFTER.DAT',$9B
afterdata DTA	C'OK'

	RUN	start
