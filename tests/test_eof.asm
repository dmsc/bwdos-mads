*************************************
* E: redirection EOF and HardCopy    *
* disable path test                  *
*************************************

	ICL	"common/testlib.inc"

T_CM	EQU	$9B	; 2 bytes COMTAB pointer

start:
	JSR	t_begin
	LDA	$0A
	STA	T_CM
	LDA	$0B
	STA	T_CM+1

	; Start HardCopy to D1:HCOPY.TXT via DIVIO Y=0
	LDA	#<hc_name
	STA	T_PTR1
	LDA	#>hc_name
	STA	T_PTR1+1
	JSR	set_comfnam

	LDY	#6
	LDA	(T_CM),Y
	STA	callptr+1
	INY
	LDA	(T_CM),Y
	STA	callptr+2
	LDY	#0
	JSR	callptr
	JSR	t_check_ok

	; Stop the STARTUP batch with XDIVIO Y=1; HardCopy stays active
	LDY	#8
	LDA	(T_CM),Y
	STA	callptr+1
	INY
	LDA	(T_CM),Y
	STA	callptr+2
	LDY	#1
	JSR	callptr
	JSR	t_check_ok

	; ECHOFLG (COMTAB-8) must still be active
	LDA	T_CM
	SEC
	SBC	#8
	STA	T_PTR2
	LDA	T_CM+1
	SBC	#0
	STA	T_PTR2+1
	LDY	#0
	LDA	(T_PTR2),Y
	CMP	#$FF
	BNE	eof_active
	LDA	#0
	STA	T_EXP
	LDA	#$FF
	JMP	t_fail
eof_active:

	; Read from E: channel 0 with stdin at EOF -> EGET RTS path
	LDA	#<buf
	STA	ICBAL+0
	LDA	#>buf
	STA	ICBAH+0
	LDA	#1
	STA	ICBLL+0
	LDA	#0
	STA	ICBLH+0
	LDA	#7		; GETCHR
	STA	ICCOM+0
	LDX	#0
	JSR	CIOV
	SETEXP	EOFERR
	JSR	t_check_err

	; Stop HardCopy Y=0 and verify ECHOFLG restored to $FF
	LDY	#8
	LDA	(T_CM),Y
	STA	callptr+1
	INY
	LDA	(T_CM),Y
	STA	callptr+2
	LDY	#0
	JSR	callptr
	JSR	t_check_ok
	LDY	#0
	LDA	(T_PTR2),Y
	SETEXP	$FF
	JSR	t_check_a

	JMP	t_pass

callptr:
	JMP	$FFFF

set_comfnam:
	LDA	T_CM
	CLC
	ADC	#33
	STA	T_PTR2
	LDA	T_CM+1
	ADC	#0
	STA	T_PTR2+1
	LDY	#0
sc_loop:
	LDA	(T_PTR1),Y
	STA	(T_PTR2),Y
	CMP	#$9B
	BEQ	sc_done
	INY
	BNE	sc_loop
sc_done:
	RTS

hc_name	DTA	C'D1:HCOPY.TXT',$9B
buf	.ds	8

	RUN	start
