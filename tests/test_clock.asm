*************************************
* CLOCK.SYS install/remove test     *
*************************************

	ICL	"common/testlib.inc"

; Local zero-page variables (testlib uses $80-$9A)
V_PTR	EQU	$9B	; 2 bytes: scratch pointer

start:
	JSR	t_begin
	SETSTEP	1

	; First invocation runs with CLOCK ON; second runs after CLOCK OFF.
	LDA	#<marker
	STA	T_NAME
	LDA	#>marker
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	CPY	#FNTFND
	BEQ	first_run
	; Marker exists -> must be the second (CLOCK OFF) run.
	JSR	t_check_ok
	JMP	second_run

first_run:
	; Clock driver must have replaced both vectors.
	LDA	$706
	STA	V_PTR
	LDA	$707
	STA	V_PTR+1
	LDY	#0
	LDA	(V_PTR),Y
	CMP	#$60
	BEQ	bad_installed
	LDA	$708
	STA	V_PTR
	LDA	$709
	STA	V_PTR+1
	LDY	#0
	LDA	(V_PTR),Y
	CMP	#$60
	BEQ	bad_installed

	; Installing the resident driver must raise MEMLO.
	JSR	load_baseline
	LDY	#0
	LDA	(V_PTR),Y
	STA	T_TMP
	INY
	LDA	(V_PTR),Y
	STA	T_TMP2
	LDA	$02E7
	CMP	T_TMP
	BNE	mem_raised
	LDA	$02E8
	CMP	T_TMP2
	BNE	mem_raised
	LDA	T_TMP
	STA	T_EXP
	LDA	$02E7
	JMP	t_fail
mem_raised:

	; Create marker file, exercising the installed clock timestamp path.
	LDA	#<marker
	STA	T_NAME
	LDA	#>marker
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<marker_data
	STA	T_BUF
	LDA	#>marker_data
	STA	T_BUF+1
	LDA	#1
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_write
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	JMP	(10)

bad_installed:
	LDA	#0
	STA	T_EXP
	LDA	#$60
	JMP	t_fail

second_run:
	SETSTEP	2
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	; Removing the driver must restore the default RTS vectors.
	LDA	$706
	STA	V_PTR
	LDA	$707
	STA	V_PTR+1
	LDY	#0
	LDA	(V_PTR),Y
	SETEXP	$60
	JSR	t_check_a
	LDA	$708
	STA	V_PTR
	LDA	$709
	STA	V_PTR+1
	LDY	#0
	LDA	(V_PTR),Y
	SETEXP	$60
	JSR	t_check_a

	; MEMLO must be restored to the initial value from COMTAB+30.
	JSR	load_baseline
	LDY	#0
	LDA	(V_PTR),Y
	STA	T_EXP
	LDA	$02E7
	JSR	t_check_a
	INY
	LDA	(V_PTR),Y
	STA	T_EXP
	LDA	$02E8
	JSR	t_check_a

	; Remove marker file.
	LDA	#<marker
	STA	T_NAME
	LDA	#>marker
	STA	T_NAME+1
	LDA	#33
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok

	JMP	t_pass

; V_PTR = pointer at COMTAB+30 (initial SMEMLO/MEMLO value)
load_baseline:
	LDA	$0A
	CLC
	ADC	#30
	STA	V_PTR
	LDA	$0B
	ADC	#0
	STA	V_PTR+1
	RTS

marker	DTA	C'D1:CLKMARK.DAT',$9B
marker_data DTA C'X'

	RUN	start
