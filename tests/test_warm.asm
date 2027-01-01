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
	; Simulate the XL OS WARMSV/PRS memory and handler reset:
	; - WARMST=$FF, clear page 2 and page 3 up to ACMVAR ($03EC)
	; - clear page 0 $10-$7F
	; - restore power-up bytes, margins, memory pointers
	; - restore default HATABS (P,C,E,S,K)
	; - CIOINV clears IOCBs; re-open screen editor IOCB0 via CIOV
	; (interrupt/cartridge setup is omitted; mini65 has no IRQ emulation)
	LDA	$02E4
	STA	saved_ramsiz
	LDA	$02E5
	STA	saved_memtop
	LDA	$02E6
	STA	saved_memtop+1
	LDA	$6A
	STA	saved_ramtop
	; save screen related state
	LDA	$58
	STA	saved_savmsc
	LDA	$59
	STA	saved_savmsc+1
	LDA	$0230
	STA	saved_sdlstl
	LDA	$0231
	STA	saved_sdlstl+1
	LDA	$5E
	STA	saved_oldadr
	LDA	$5F
	STA	saved_oldadr+1

	; WARMST = $FF
	LDA	#$FF
	STA	$08

	; clear page 2 ($0200-$02FF) and page 3 ($0300-$03EC)
	LDX	#0
os_clr23:
	LDA	#0
	STA	$0200,X
	CPX	#$ED		; low ACMVAR
	BCS	os_skip3
	STA	$0300,X
os_skip3:
	DEX
	BNE	os_clr23

	; clear page 0 from $10 to $7F
	LDX	#$10
os_clr0:
	LDA	#0
	STA	$00,X
	INX
	CPX	#$80
	BNE	os_clr0

	; restore power-up validation bytes
	LDA	#$5C
	STA	$033D
	LDA	#$93
	STA	$033E
	LDA	#$25
	STA	$033F

	; restore screen/editor fields initialized by OS
	LDA	#2
	STA	$52		; LMARGN
	LDA	#39
	STA	$53		; RMARGN
	LDA	#0
	STA	$54		; ROWCRS
	LDA	#2
	STA	$55		; COLCRS low
	STA	$56		; COLCRS high
	STA	$57		; DINDEX
	LDA	saved_savmsc
	STA	$58
	LDA	saved_savmsc+1
	STA	$59
	LDA	saved_sdlstl
	STA	$0230
	LDA	saved_sdlstl+1
	STA	$0231
	LDA	saved_oldadr
	STA	$5E
	LDA	saved_oldadr+1
	STA	$5F
	LDA	#64
	STA	$02BE		; SHFLOK
	LDA	#$FF
	STA	$02FC		; CH
	LDA	#0
	STA	$02F0		; CRSINH
	STA	$02FE		; DSPFLG

	; ISW memory initialization (MEMLO=$0700; preserve RAM size/MEMTOP)
	LDA	saved_ramsiz
	STA	$02E4
	LDA	saved_ramtop
	STA	$6A		; RAMTOP
	LDA	saved_memtop
	STA	$02E5
	LDA	saved_memtop+1
	STA	$02E6
	LDA	#$00
	STA	$02E7
	LDA	#$07
	STA	$02E8

	; copy default handler table THAV (P,C,E,S,K) into HATABS
	LDX	#14
os_hat:
	LDA	hat_default,X
	STA	$031A,X
	DEX
	BPL	os_hat

	; initialize IOCBs via CIOINV
	JSR	$E46E

	; open screen editor IOCB0 using CIOV OPEN "E:"
	LDX	#0
	LDA	#3		; OPEN
	STA	ICCOM,X
	LDA	#<seds
	STA	ICBAL,X
	LDA	#>seds
	STA	ICBAH,X
	LDA	#$0C		; OPNIN+OPNOT
	STA	ICAX1,X
	JSR	CIOV
	JSR	t_check_ok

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
	; OS warmstart markers/fields
	LDA	$08
	SETEXP	$FF
	JSR	t_check_a
	LDA	$033D
	SETEXP	$5C
	JSR	t_check_a
	LDA	$033E
	SETEXP	$93
	JSR	t_check_a
	LDA	$033F
	SETEXP	$25
	JSR	t_check_a
	LDA	$52
	SETEXP	2
	JSR	t_check_a
	LDA	$53
	SETEXP	39
	JSR	t_check_a
	; stop the restarted batch through XDIVIO Y=1 so BW-DOS restores
	; the original E: handler entry in HATABS
	LDA	$0A
	STA	T_CM
	LDA	$0B
	STA	T_CM+1
	LDY	#8
	LDA	(T_CM),Y
	STA	callptr+1
	INY
	LDA	(T_CM),Y
	STA	callptr+2
	LDY	#1
	JSR	callptr
	JSR	t_check_ok

	; HATABS default handlers P,C,E,S,K plus DOS D entry
	LDX	#0
	LDY	#0
hat_check:
	LDA	$031A,X
	CMP	hat_default,Y
	BNE	hat_bad
	INX
	INY
	CPY	#15
	BNE	hat_check
	LDA	$031A+15
	SETEXP	'D'
	JSR	t_check_a
	LDX	#16
	LDA	$031A,X
	INX
	ORA	$031A,X
	BNE	hat_d_ptr_ok
hat_bad:
	LDA	#0
	STA	T_EXP
	LDA	#$E1
	JMP	t_fail
hat_d_ptr_ok:
	; IOCB0 must be open for E: (handler offset 6)
	LDA	$0340
	SETEXP	6
	JSR	t_check_a
	; IOCB2 (used in phase 1) must have been cleared by CIOINV
	LDA	$0360
	SETEXP	$FF
	JSR	t_check_a
	LDA	$0362
	SETEXP	0
	JSR	t_check_a
	LDA	$0364
	ORA	$0365
	BNE	iocb2_bad
	LDA	$0366
	SETEXP	$2F
	JSR	t_check_a
	LDA	$0367
	SETEXP	$E5
	JSR	t_check_a
	JMP	iocb2_ok
iocb2_bad:
	LDA	#0
	STA	T_EXP
	LDA	#$E2
	JMP	t_fail
iocb2_ok:
	; DOS MEMLO restored to SMEMLO from COMTAB+30
	LDA	$0A
	STA	T_CM
	LDA	$0B
	STA	T_CM+1
	LDY	#30
	LDA	(T_CM),Y
	CMP	$02E7
	BNE	memlo_bad
	INY
	LDA	(T_CM),Y
	CMP	$02E8
	BNE	memlo_bad
	JMP	memlo_ok
memlo_bad:
	LDA	$02E7
	STA	T_ACT
	LDA	$0A
	STA	T_CM
	LDA	$0B
	STA	T_CM+1
	LDY	#30
	LDA	(T_CM),Y
	STA	T_EXP
	LDA	$02E7
	JMP	t_fail
memlo_ok:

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
seds	DTA	C'E:',$9B
hat_default DTA C'P',$30,$E4
	DTA	C'C',$40,$E4
	DTA	C'E',$00,$E4
	DTA	C'S',$10,$E4
	DTA	C'K',$20,$E4
saved_ramsiz .ds 1
saved_ramtop .ds 1
saved_memtop .ds 2
saved_savmsc .ds 2
saved_sdlstl .ds 2
saved_oldadr .ds 2
buf	.ds	16

	RUN	start
