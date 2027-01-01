*************************************
* Command processor/batch/utility   *
* coverage test                     *
*************************************

	ICL	"common/testlib.inc"

start:
	JSR	t_begin
	; The preceding batch commands and utilities are checked by the
	; host-side filesystem verifier; verify one known file here too.
	LDA	#<readme
	STA	T_NAME
	LDA	#>readme
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#14
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok
	LDA	#<readmedata
	STA	T_PTR1
	LDA	#>readmedata
	STA	T_PTR1+1
	LDA	#<buf
	STA	T_PTR2
	LDA	#>buf
	STA	T_PTR2+1
	LDA	#14
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_check_mem
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	JMP	t_pass

readme	DTA	C'D1:README.TXT',$9B
readmedata DTA	C'README CONTENT'
buf	.ds	32

	RUN	start
