*************************************
* Directory operation tests         *
*************************************

	ICL	"common/testlib.inc"

T_CNT	EQU	$9B

start:
	JSR	t_begin

* --- Step 1: create nested directories ---
	SETSTEP 1
	LDA	#<d1name
	STA	T_NAME
	LDA	#>d1name
	STA	T_NAME+1
	LDA	#42
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok

	LDA	#<subname
	STA	T_NAME
	LDA	#>subname
	STA	T_NAME+1
	LDA	#42
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok

	LDA	#<deepname
	STA	T_NAME
	LDA	#>deepname
	STA	T_NAME+1
	LDA	#42
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok
	CHECKPOINT

* --- Step 2: create files in each directory ---
	SETSTEP 2
	LDA	#<aname
	STA	T_NAME
	LDA	#>aname
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<adata
	STA	T_BUF
	LDA	#>adata
	STA	T_BUF+1
	LDA	#3
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_write
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	LDA	#<bname
	STA	T_NAME
	LDA	#>bname
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<bdata
	STA	T_BUF
	LDA	#>bdata
	STA	T_BUF+1
	LDA	#5
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_write
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	LDA	#<cname
	STA	T_NAME
	LDA	#>cname
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<cdata
	STA	T_BUF
	LDA	#>cdata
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

	; root file ROOT.DAT
	LDA	#<rootname
	STA	T_NAME
	LDA	#>rootname
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<rootdata
	STA	T_BUF
	LDA	#>rootdata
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

* --- Step 3: CD, relative open/read/create, CD back to root ---
	SETSTEP 3
	LDA	#<cwd_sub
	STA	T_NAME
	LDA	#>cwd_sub
	STA	T_NAME+1
	LDA	#44
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok

	; read B.DAT via D1: after CD should resolve in current dir
	LDA	#<relbname
	STA	T_NAME
	LDA	#>relbname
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
	LDA	#<bdata
	STA	T_PTR1
	LDA	#>bdata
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

	; create relative REL.DAT in current directory
	LDA	#<relname
	STA	T_NAME
	LDA	#>relname
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<reldata
	STA	T_BUF
	LDA	#>reldata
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

	; CD back to root
	LDA	#<cwd_root
	STA	T_NAME
	LDA	#>cwd_root
	STA	T_NAME+1
	LDA	#44
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok

	; Verify root-relative ROOT.DAT opens (would fail if cwd not root)
	LDA	#<rootname
	STA	T_NAME
	LDA	#>rootname
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	CHECKPOINT

* --- Step 4: delete C.DAT, RD DEEP; error tests for RD nonempty/missing ---
	SETSTEP 4
	LDA	#<cname
	STA	T_NAME
	LDA	#>cname
	STA	T_NAME+1
	LDA	#33
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok

	LDA	#<deepname
	STA	T_NAME
	LDA	#>deepname
	STA	T_NAME+1
	LDA	#43
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok

	; RD non-empty SUB should fail with EPERM
	LDA	#<subname
	STA	T_NAME
	LDA	#>subname
	STA	T_NAME+1
	LDA	#43
	LDX	#$20
	JSR	t_xio_name
	SETEXP EPERM
	JSR	t_check_err

	; RD missing returns file not found
	LDA	#<missingdir
	STA	T_NAME
	LDA	#>missingdir
	STA	T_NAME+1
	LDA	#43
	LDX	#$20
	JSR	t_xio_name
	SETEXP FNTFND
	JSR	t_check_err

	; CD missing should fail with DIRNFD
	LDA	#<missingdir
	STA	T_NAME
	LDA	#>missingdir
	STA	T_NAME+1
	LDA	#44
	LDX	#$20
	JSR	t_xio_name
	SETEXP DIRNFD
	JSR	t_check_err
	CHECKPOINT

* --- Step 5: create many entries in BIGDIR crossing sector boundaries ---
	SETSTEP 5
	LDA	#<bigdirname
	STA	T_NAME
	LDA	#>bigdirname
	STA	T_NAME+1
	LDA	#42
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok

	; initialize counter and mutable name buffer
	LDA	#0
	STA	T_CNT
	LDX	#0
copy_bigbang:
	LDA	bigfile_template,X
	STA	bigfile_name,X
	INX
	CPX	#bigfile_len
	BNE	copy_bigbang

	LDA	#20
	STA	T_CNT
bigfile_loop:
	; open write, close to create empty file
	LDA	#<bigfile_name
	STA	T_NAME
	LDA	#>bigfile_name
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	; increment two decimal digits in name
	INC	bigfile_name+12
	LDA	bigfile_name+12
	CMP	#'9'+1
	BCC	bigfile_inc_ok
	LDA	#'0'
	STA	bigfile_name+12
	INC	bigfile_name+11
bigfile_inc_ok:
	DEC	T_CNT
	BNE	bigfile_loop
	CHECKPOINT

* --- Step 6: delete all entries in BIGDIR, then RD BIGDIR ---
	SETSTEP 6
	; reset name template digits to "00"
	LDX	#0
copy_bigbang2:
	LDA	bigfile_template,X
	STA	bigfile_name,X
	INX
	CPX	#bigfile_len
	BNE	copy_bigbang2

	LDA	#20
	STA	T_CNT
bigfile_del_loop:
	LDA	#<bigfile_name
	STA	T_NAME
	LDA	#>bigfile_name
	STA	T_NAME+1
	LDA	#33
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok

	INC	bigfile_name+12
	LDA	bigfile_name+12
	CMP	#'9'+1
	BCC	bigdel_inc_ok
	LDA	#'0'
	STA	bigfile_name+12
	INC	bigfile_name+11
bigdel_inc_ok:
	DEC	T_CNT
	BNE	bigfile_del_loop

	LDA	#<bigdirname
	STA	T_NAME
	LDA	#>bigdirname
	STA	T_NAME+1
	LDA	#43
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok
	CHECKPOINT

	JMP	t_pass

d1name	DTA	C'D1:DIR1',$9B
subname	DTA	C'D1:DIR1>SUB',$9B
deepname DTA	C'D1:DIR1>SUB>DEEP',$9B
cwd_sub	DTA	C'D1:DIR1>SUB',$9B
cwd_root DTA	C'D1:>',$9B
aname	DTA	C'D1:DIR1>A.DAT',$9B
rootname DTA	C'D1:ROOT.DAT',$9B
bname	DTA	C'D1:DIR1>SUB>B.DAT',$9B
cname	DTA	C'D1:DIR1>SUB>DEEP>C.DAT',$9B
relbname DTA	C'D1:B.DAT',$9B
relname	DTA	C'D1:REL.DAT',$9B
missingdir DTA	C'D1:NOPE',$9B
bigdirname DTA	C'D1:BIGDIR',$9B
bigfile_template DTA	C'D1:BIGDIR>F00.DAT',$9B
bigfile_len EQU *-bigfile_template
bigfile_name .ds 32
adata	DTA	C'AAA'
bdata	DTA	C'BBBBB'
cdata	DTA	C'CCCC'
reldata	DTA	C'RRRR'
rootdata DTA	C'ROOT'
buf	.ds	32

	RUN	start
