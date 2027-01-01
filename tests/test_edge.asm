*************************************
* Remaining reachable path coverage *
*************************************

	ICL	"common/testlib.inc"

INDEV	EQU	160
WRONLY	EQU	131
RDONLY	EQU	135

T_CM	EQU	$9B	; 2 bytes COMTAB pointer

start:
	JSR	t_begin

* --- Step 1: page 7 $70C JMP SIO compatibility entry ---
	SETSTEP	1
	LDA	#$31
	STA	$300
	LDA	#1
	STA	$301
	LDA	#$53		; SIO status
	STA	$302
	LDA	#$40
	STA	$303
	LDA	#$EA
	STA	$304
	LDA	#$02
	STA	$305
	LDA	#$0F
	STA	$306
	LDA	#4
	STA	$308
	LDA	#0
	STA	$309
	STA	$30A
	STA	$30B
	JSR	$070C
	SETEXP	1
	JSR	t_check_err
.if SECTOR_SIZE = 128
	LDA	$2EA
	SETEXP	$10
.else
	LDA	$2EA
	SETEXP	$30
.endif
	JSR	t_check_a

* --- Step 2: filename with colon in position 1 ("D:...") ---
	SETSTEP	2
	LDA	#<dcolon_name
	STA	T_NAME
	LDA	#>dcolon_name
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
	LDA	#<f1data
	STA	T_PTR1
	LDA	#>f1data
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

* --- Step 3: bare read-only open falls back to DOS directory ---
	SETSTEP	3
	LDA	#<fallback_name
	STA	T_NAME
	LDA	#>fallback_name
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
	LDA	buf
	SETEXP	'F'
	JSR	t_check_a
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

* --- Step 4: unsupported drive number D5 -> INDEV (160) ---
	SETSTEP	4
	LDA	#<d5_name
	STA	T_NAME
	LDA	#>d5_name
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	SETEXP	INDEV
	JSR	t_check_err

* --- Step 5: DELDIR on protected directory -> FNMSMT (164) ---
	SETSTEP	5
	LDA	#<pdir_name
	STA	T_NAME
	LDA	#>pdir_name
	STA	T_NAME+1
	LDA	#43
	LDX	#$20
	JSR	t_xio_name
	SETEXP	FNMSMT
	JSR	t_check_err

* --- Step 6: direct open of protected directory for update -> FNMSMT ---
	SETSTEP	6
	; Opening a protected directory with direct-directory access (+32) and
	; update mode (12+32=44) must be rejected by the protection check.
	LDA	#<pdir_name
	STA	T_NAME
	LDA	#>pdir_name
	STA	T_NAME+1
	LDA	#44
	LDX	#$10
	JSR	t_open
	SETEXP	FNMSMT
	JSR	t_check_err

	; Read-only direct access to the same protected directory still works.
	LDA	#<pdir_name
	STA	T_NAME
	LDA	#>pdir_name
	STA	T_NAME+1
	LDA	#36
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

* --- Step 7: FMS mode permission checks (LDSA errors) ---
	SETSTEP	7
	; Create an empty write-only file, then pretend current IOCB is read
	; so mini65's CIO layer forwards the GET to BW-DOS -> WRONLY (131)
	LDA	#<wo_name
	STA	T_NAME
	LDA	#>wo_name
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
	LDA	#4
	STA	ICAX1+$10
	LDX	#$10
	JSR	t_read
	SETEXP	WRONLY
	JSR	t_check_err
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	; Open read-only F1, pretend current IOCB is write -> RDONLY (135)
	LDA	#<f1_name
	STA	T_NAME
	LDA	#>f1_name
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<zbyte
	STA	T_BUF
	LDA	#>zbyte
	STA	T_BUF+1
	LDA	#1
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDA	#8
	STA	ICAX1+$10
	LDX	#$10
	JSR	t_write
	SETEXP	RDONLY
	JSR	t_check_err
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

* --- Step 8: HardCopy to K: fails on PUT and auto-disables ---
	SETSTEP	8
	LDA	$0A
	STA	T_CM
	LDA	$0B
	STA	T_CM+1
	LDA	#<k_name
	STA	T_PTR1
	LDA	#>k_name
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

	; ECHOFLG at COMTAB-8 must be active (!= $FF)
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
	BNE	hcopy_on
	LDA	#0
	STA	T_EXP
	LDA	#$FF
	JMP	t_fail
hcopy_on:
	; Writing a character triggers K: PUT error -> XDIVIO0
	LDA	#'X'
	JSR	t_putc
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

dcolon_name DTA C'D:F1.DAT',$9B
f1_name	DTA C'D1:F1.DAT',$9B
fallback_name DTA C'D1:FALLBACK.DAT',$9B
d5_name	DTA C'D5:FILE.DAT',$9B
pdir_name DTA C'D1:PDIR',$9B
wo_name	DTA C'D1:WO.DAT',$9B
k_name	DTA C'K:',$9B
f1data	DTA C'HELLO'
zbyte	DTA	$5A
buf	.ds	16

	RUN	start
