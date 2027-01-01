*************************************
* CP CAR command test               *
*************************************

	ICL	"common/testlib.inc"

start:
	JSR	t_begin
	; marker written by cartridge START routine
	LDA	$A2
	SETEXP	$5A
	JSR	t_check_a
	; cartridge ROM mapping and header bytes
	LDA	$A000
	SETEXP	$C5
	JSR	t_check_a
	LDA	$BFFC
	SETEXP	0
	JSR	t_check_a
	LDA	$BFFD
	SETEXP	5
	JSR	t_check_a
	JMP	t_pass

	RUN	start
