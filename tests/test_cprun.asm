*************************************
* CP LOAD/RUN command test          *
*************************************

	ICL	"common/testlib.inc"

start:
	JSR	t_begin
	; CPRUN.COM increments $A2 and returns to CP via JMP ($000A)
	LDA	$A2
	SETEXP	2
	JSR	t_check_a
	JMP	t_pass

	RUN	start
