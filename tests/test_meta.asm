*************************************
* Rename/protect/unprotect tests    *
*************************************

	ICL	"common/testlib.inc"

start:
	JSR	t_begin

* --- Step 1: create, rename, verify old missing/new contents ---
	SETSTEP 1
	LDA	#<oldname
	STA	T_NAME
	LDA	#>oldname
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<data
	STA	T_BUF
	LDA	#>data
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

	LDA	#<rename_str
	STA	T_NAME
	LDA	#>rename_str
	STA	T_NAME+1
	LDA	#32
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok

	LDA	#<oldname
	STA	T_NAME
	LDA	#>oldname
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	SETEXP FNTFND
	JSR	t_check_err

	LDA	#<newname
	STA	T_NAME
	LDA	#>newname
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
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
	LDA	#<data
	STA	T_PTR1
	LDA	#>data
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

* --- Step 2: protect, verify write/delete blocked, unprotect, delete ---
	SETSTEP 2
	LDA	#<newname
	STA	T_NAME
	LDA	#>newname
	STA	T_NAME+1
	LDA	#35
	LDX	#$60
	JSR	t_xio_name
	JSR	t_check_ok

	; opening protected file for write fails FNMSMT
	LDA	#<newname
	STA	T_NAME
	LDA	#>newname
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	SETEXP FNMSMT
	JSR	t_check_err

	; deleting protected file returns FNTFND
	LDA	#<newname
	STA	T_NAME
	LDA	#>newname
	STA	T_NAME+1
	LDA	#33
	LDX	#$60
	JSR	t_xio_name
	SETEXP FNTFND
	JSR	t_check_err

	; reading protected file still works
	LDA	#<newname
	STA	T_NAME
	LDA	#>newname
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	; unprotect and delete
	LDA	#<newname
	STA	T_NAME
	LDA	#>newname
	STA	T_NAME+1
	LDA	#36
	LDX	#$60
	JSR	t_xio_name
	JSR	t_check_ok
	LDA	#<newname
	STA	T_NAME
	LDA	#>newname
	STA	T_NAME+1
	LDA	#33
	LDX	#$60
	JSR	t_xio_name
	JSR	t_check_ok
	LDA	#<newname
	STA	T_NAME
	LDA	#>newname
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	SETEXP FNTFND
	JSR	t_check_err
	CHECKPOINT

* --- Step 3: create final file ---
	SETSTEP 3
	LDA	#<finalname
	STA	T_NAME
	LDA	#>finalname
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<finaldata
	STA	T_BUF
	LDA	#>finaldata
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

oldname	DTA	C'D1:OLD.DAT',$9B
newname	DTA	C'D1:NEW.DAT',$9B
rename_str DTA	C'D1:OLD.DAT,NEW.DAT',$9B
finalname DTA	C'D1:FINAL.DAT',$9B
data	DTA	C'DATA'
finaldata DTA	C'META'
buf	.ds	16

	RUN	start
