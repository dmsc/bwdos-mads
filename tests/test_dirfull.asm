*************************************
* Directory-full and slot reuse test*
*************************************

	ICL	"common/testlib.inc"

start:
	JSR	t_begin

* --- Step 1: new entry in full directory fails DIRFLL ---
	SETSTEP 1
	LDA	#<newname
	STA	T_NAME
	LDA	#>newname
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	SETEXP DIRFLL
	JSR	t_check_err
	CHECKPOINT

* --- Step 2: delete one entry, then creating NEW.DAT succeeds ---
	SETSTEP 2
	LDA	#<delname
	STA	T_NAME
	LDA	#>delname
	STA	T_NAME+1
	LDA	#33
	LDX	#$60
	JSR	t_xio_name
	JSR	t_check_ok

	LDA	#<newname
	STA	T_NAME
	LDA	#>newname
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<newdata
	STA	T_BUF
	LDA	#>newdata
	STA	T_BUF+1
	LDA	#4
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_write
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	CHECKPOINT
	JMP	t_pass

newname	DTA	C'D1:FULLDIR>NEW.DAT',$9B
delname	DTA	C'D1:FULLDIR>F0000',$9B
newdata	DTA	C'NEWD'

	RUN	start
