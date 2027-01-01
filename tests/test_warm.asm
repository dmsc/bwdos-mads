*************************************
* DOSINI warm-reset / restart test  *
*************************************

	ICL	"common/testlib.inc"

; Local variables
T_CM	EQU	$9B	; 2 bytes COMTAB pointer

start:
	JSR	t_begin

	; Phase detection: does STAGE2.DAT already exist?
	LDA	#<stage2name
	STA	T_NAME
	LDA	#>stage2name
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	TYA
	BPL	phase2_open
	CPY	#FNTFND
	BEQ	phase1
	SETEXP	FNTFND
	JSR	t_check_err
	JMP	t_pass		; unreachable after fail

phase2_open:
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	JMP	phase2

* --- Phase 1: prepare disk and trigger DOSINI reset path ---
phase1:
	SETSTEP	1
	; create STAGE2.DAT (marks phase 2)
	LDA	#<stage2name
	STA	T_NAME
	LDA	#>stage2name
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<stage2data
	STA	T_BUF
	LDA	#>stage2data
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

	SETSTEP	2
	; enter SUB so warm reset must restore root CWD
	LDA	#<cwd_sub
	STA	T_NAME
	LDA	#>cwd_sub
	STA	T_NAME+1
	LDA	#44
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok

	SETSTEP	3
	; remove the current STARTUP.BAT
	LDA	#<startup_name
	STA	T_NAME
	LDA	#>startup_name
	STA	T_NAME+1
	LDA	#33
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok

	SETSTEP	4
	; write a new STARTUP.BAT that runs TEST2.COM
	LDA	#<startup_name
	STA	T_NAME
	LDA	#>startup_name
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<new_startup
	STA	T_BUF
	LDA	#>new_startup
	STA	T_BUF+1
	LDA	#<new_startup_len
	STA	T_LEN
	LDA	#>new_startup_len
	STA	T_LEN+1
	LDX	#$10
	JSR	t_write
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	SETSTEP	5
	; force RESET's DEC $47 / RINIT / CMTAD path and call DOSINI
	LDA	#0
	STA	$47
	LDA	$0A
	STA	T_CM
	LDA	$0B
	STA	T_CM+1
	LDY	#32		; INCOMND at COMTAB+32
	LDA	#$FF
	STA	(T_CM),Y
	LDA	$0C		; DOSINI vector
	STA	callptr+1
	LDA	$0D
	STA	callptr+2
	JSR	callptr
	; RINIT/CMTAD path must re-enter CP, never return here
	LDA	#0
	STA	T_EXP
	LDA	#$EE
	JMP	t_fail

callptr:
	JMP	$FFFF

* --- Phase 2: reloaded TEST2.COM after warm reset ---
phase2:
	SETSTEP	6
	; RESET decremented $47 from 0 to $FF
	LDA	$47
	SETEXP	$FF
	JSR	t_check_a

	; CWD must have been reset to root: relative D1:MARKER.DAT opens
	LDA	#<marker_rel
	STA	T_NAME
	LDA	#>marker_rel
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
	LDA	#<marker_data
	STA	T_PTR1
	LDA	#>marker_data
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

	; verify STAGE2.DAT survived the reset
	LDA	#<stage2name
	STA	T_NAME
	LDA	#>stage2name
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#2
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok
	LDA	#<stage2data
	STA	T_PTR1
	LDA	#>stage2data
	STA	T_PTR1+1
	LDA	#<buf
	STA	T_PTR2
	LDA	#>buf
	STA	T_PTR2+1
	LDA	#2
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_check_mem
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	; write AFTER.DAT relative to restored root CWD
	LDA	#<after_rel
	STA	T_NAME
	LDA	#>after_rel
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<after_data
	STA	T_BUF
	LDA	#>after_data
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

stage2name DTA	C'D1:>STAGE2.DAT',$9B
stage2data DTA	C'S2'
cwd_sub	DTA	C'D1:SUB',$9B
startup_name DTA C'D1:>STARTUP.BAT',$9B
new_startup DTA	C'TEST2',$9B
new_startup_len EQU *-new_startup
marker_rel DTA	C'D1:MARKER.DAT',$9B
marker_data DTA C'POST'
after_rel DTA	C'D1:AFTER.DAT',$9B
after_data DTA	C'OK'
buf	.ds	16

	RUN	start
