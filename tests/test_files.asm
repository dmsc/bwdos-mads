*************************************
* File operation tests for BW-DOS   *
*************************************

	ICL	"common/testlib.inc"

start:
	JSR	t_begin

* --- Step 1: create F1, write HELLO, close ---
	SETSTEP 1
	LDA	#<f1name
	STA	T_NAME
	LDA	#>f1name
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok

	LDA	#<hello
	STA	T_BUF
	LDA	#>hello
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
	CHECKPOINT

* --- Step 2: read F1 and verify HELLO ---
	SETSTEP 2
	LDA	#<f1name
	STA	T_NAME
	LDA	#>f1name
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

	LDA	#<hello
	STA	T_PTR1
	LDA	#>hello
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

* --- Step 3: truncate F1 by opening for write and closing ---
	SETSTEP 3
	LDA	#<f1name
	STA	T_NAME
	LDA	#>f1name
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	CHECKPOINT

* Verify empty file returns EOF
	LDA	#<f1name
	STA	T_NAME
	LDA	#>f1name
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#1
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	SETEXP EOFERR
	LDX	#$10
	JSR	t_read
	JSR	t_check_err
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

* --- Step 4: append ABC ---
	SETSTEP 4
	LDA	#<f1name
	STA	T_NAME
	LDA	#>f1name
	STA	T_NAME+1
	LDA	#9
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<abc
	STA	T_BUF
	LDA	#>abc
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
	CHECKPOINT

* --- Step 5: append DEF, verify ABCDEF ---
	SETSTEP 5
	LDA	#<f1name
	STA	T_NAME
	LDA	#>f1name
	STA	T_NAME+1
	LDA	#9
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<def
	STA	T_BUF
	LDA	#>def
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

	LDA	#<f1name
	STA	T_NAME
	LDA	#>f1name
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#6
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok
	LDA	#<abcdef
	STA	T_PTR1
	LDA	#>abcdef
	STA	T_PTR1+1
	LDA	#<buf
	STA	T_PTR2
	LDA	#>buf
	STA	T_PTR2+1
	LDA	#6
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_check_mem
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	CHECKPOINT

* --- Step 6: update mode test on F2 ---
	SETSTEP 6
	; create F2 with 32 bytes of pattern seed 5
	LDA	#<f2name
	STA	T_NAME
	LDA	#>f2name
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok

	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDA	#5
	STA	T_SEED
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#32
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_fill_pattern
	LDA	#32
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_write
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	; open update mode
	LDA	#<f2name
	STA	T_NAME
	LDA	#>f2name
	STA	T_NAME+1
	LDA	#12
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok

	; read 16 bytes
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#16
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok

	; generate expected bytes 0..15
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDA	#<expbuf
	STA	T_BUF
	LDA	#>expbuf
	STA	T_BUF+1
	LDA	#16
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_fill_pattern
	LDA	#<expbuf
	STA	T_PTR1
	LDA	#>expbuf
	STA	T_PTR1+1
	LDA	#<buf
	STA	T_PTR2
	LDA	#>buf
	STA	T_PTR2+1
	LDA	#16
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_check_mem

	; NOTE should report position 16
	LDX	#$10
	JSR	t_note
	JSR	t_check_ok
	LDA	T_POS
	SETEXP 16
	JSR	t_check_a
	LDA	T_POS+1
	SETEXP 0
	JSR	t_check_a
	LDA	T_POS+2
	SETEXP 0
	JSR	t_check_a

	; POINT to 8, read 4 bytes
	LDA	#8
	STA	T_POS
	LDA	#0
	STA	T_POS+1
	STA	T_POS+2
	LDX	#$10
	JSR	t_point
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

	; expected bytes 8..11
	LDA	#8
	STA	T_POS
	LDA	#0
	STA	T_POS+1
	STA	T_POS+2
	LDA	#<expbuf
	STA	T_BUF
	LDA	#>expbuf
	STA	T_BUF+1
	LDA	#4
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_fill_pattern
	LDA	#<expbuf
	STA	T_PTR1
	LDA	#>expbuf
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

	; NOTE should report position 12
	LDX	#$10
	JSR	t_note
	JSR	t_check_ok
	LDA	T_POS
	SETEXP 12
	JSR	t_check_a

	; POINT to 30, write 4 bytes -> length 34
	LDA	#30
	STA	T_POS
	LDA	#0
	STA	T_POS+1
	STA	T_POS+2
	LDX	#$10
	JSR	t_point
	JSR	t_check_ok
	LDA	#<tailbytes
	STA	T_BUF
	LDA	#>tailbytes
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

	; Verify F2 length and contents via GETLEN + read
	LDA	#<f2name
	STA	T_NAME
	LDA	#>f2name
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDX	#$10
	JSR	t_getlen
	JSR	t_check_ok
	LDA	T_POS
	SETEXP 34
	JSR	t_check_a
	LDA	T_POS+1
	SETEXP 0
	JSR	t_check_a
	LDA	T_POS+2
	SETEXP 0
	JSR	t_check_a
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

* --- Step 7: delete temp file and error paths ---
	SETSTEP 7
	LDA	#<f3name
	STA	T_NAME
	LDA	#>f3name
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<tmpdata
	STA	T_BUF
	LDA	#>tmpdata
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

	; delete F3 on channel 2
	LDA	#<f3name
	STA	T_NAME
	LDA	#>f3name
	STA	T_NAME+1
	LDA	#33
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok
	CHECKPOINT

	; open missing F3 should fail with FNTFND
	LDA	#<f3name
	STA	T_NAME
	LDA	#>f3name
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	SETEXP FNTFND
	JSR	t_check_err

	; open missing F4 should fail with FNTFND
	LDA	#<f4name
	STA	T_NAME
	LDA	#>f4name
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	SETEXP FNTFND
	JSR	t_check_err

	; write to read-only F1 should fail with RDONLY=135
	LDA	#<f1name
	STA	T_NAME
	LDA	#>f1name
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<tmpdata
	STA	T_BUF
	LDA	#>tmpdata
	STA	T_BUF+1
	LDA	#1
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	SETEXP 135
	JSR	t_write
	JSR	t_check_err
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	; read from write-only F5 should fail with WRONLY=131
	LDA	#<f5name
	STA	T_NAME
	LDA	#>f5name
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#1
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	SETEXP 131
	JSR	t_read
	JSR	t_check_err
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	; delete empty F5
	LDA	#<f5name
	STA	T_NAME
	LDA	#>f5name
	STA	T_NAME+1
	LDA	#33
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok

* Pass
	JMP	t_pass

f1name	DTA	C'D1:F1.DAT',$9B
f2name	DTA	C'D1:F2.DAT',$9B
f3name	DTA	C'D1:F3.DAT',$9B
f4name	DTA	C'D1:F4.DAT',$9B
f5name	DTA	C'D1:F5.DAT',$9B
hello	DTA	C'HELLO'
abc	DTA	C'ABC'
def	DTA	C'DEF'
abcdef	DTA	C'ABCDEF'
tmpdata	DTA	C'TMP'
tailbytes DTA	$AA,$BB,$CC,$DD
buf	.ds	64
expbuf	.ds	64

	RUN	start

