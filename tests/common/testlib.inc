*************************************
* Common helpers for BW-DOS tests   *
*************************************

; Defaults for optional build-time defines
.ifndef STOP_AFTER
STOP_AFTER = 0
.endif

.ifndef SECTOR_SIZE
SECTOR_SIZE = 128
.endif

.ifndef DISK_SECTORS
DISK_SECTORS = 720
.endif

; Atari IOCB layout (offset 0 of each 16-byte IOCB)
IOCB	EQU	$340
ICHID	EQU	$340
ICDNO	EQU	$341
ICCOM	EQU	$342
ICSTA	EQU	$343
ICBAL	EQU	$344
ICBAH	EQU	$345
ICPTL	EQU	$346
ICPTH	EQU	$347
ICBLL	EQU	$348
ICBLH	EQU	$349
ICAX1	EQU	$34A
ICAX2	EQU	$34B
ICAX3	EQU	$34C
ICAX4	EQU	$34D
ICAX5	EQU	$34E
CIOV	EQU	$E456

; BW-DOS FMS error codes
EOFERR	EQU	136
DSKFMT	EQU	148
DIRNFD	EQU	150
FEXIST	EQU	151
NOTBIN	EQU	152
BADPRM	EQU	156
TMOF	EQU	161
DSKFLL	EQU	162
FATLIO	EQU	163
FNMSMT	EQU	164
PDLERR	EQU	166
EPERM	EQU	167
DINVCM	EQU	168
DIRFLL	EQU	169
FNTFND	EQU	170

; Work variables in free zero-page area
T_STEP	EQU	$80
T_SUB	EQU	$81
T_EXP	EQU	$82
T_ACT	EQU	$83
T_MODE	EQU	$84
T_STOP_AT EQU	$85
T_NAME	EQU	$86	; 2 bytes
T_BUF	EQU	$88	; 2 bytes
T_LEN	EQU	$8A	; 2 bytes
T_PTR1	EQU	$8C	; 2 bytes
T_PTR2	EQU	$8E	; 2 bytes
T_POS	EQU	$90	; 3 bytes
T_SEED	EQU	$93
T_TMP	EQU	$94
T_TMP2	EQU	$95
T_CHUNK	EQU	$9A

.MACRO SETSTEP N
	PHA
	LDA	#:N
	STA	T_STEP
	PLA
.MEND

.MACRO SETEXP N
	PHA
	LDA	#:N
	STA	T_EXP
	PLA
.MEND

.MACRO SETSUB N
	PHA
	LDA	#:N
	STA	T_SUB
	PLA
.MEND

.MACRO CHECKPOINT
	JSR	t_checkpoint
.MEND

	ORG	$3000

; Initialize test library state (call once at program start)
t_begin:
	LDA	#STOP_AFTER
	STA	T_STOP_AT
	LDA	#0
	STA	T_STEP
	STA	T_SUB
	RTS

; Stop early with PASS when running a checkpoint prefix
t_checkpoint:
	LDA	T_STOP_AT
	BEQ	t_cp_cont
	CMP	T_STEP
	BNE	t_cp_cont
	JMP	t_pass
t_cp_cont:
	RTS

; Print one character in A to E: via channel 0
t_putc:
	STA	t_emit_char
	LDA	#<t_emit_char
	STA	ICBAL
	LDA	#>t_emit_char
	STA	ICBAH
	LDA	#1
	STA	ICBLL
	LDA	#0
	STA	ICBLH
	LDA	#11
	STA	ICCOM
	LDX	#0
	JSR	CIOV
	RTS

; Print byte in A as two uppercase hex digits
t_hex:
	PHA
	LSR
	LSR
	LSR
	LSR
	JSR	t_hex_nib
	PLA
	AND	#$0F
t_hex_nib:
	CLC
	ADC	#'0'
	CMP	#':'
	BCC	t_hex_nib2
	ADC	#6
t_hex_nib2:
	JMP	t_putc

; Print string: T_PTR1 = address, T_LEN = length
t_print:
	LDA	T_PTR1
	STA	ICBAL
	LDA	T_PTR1+1
	STA	ICBAH
	LDA	T_LEN
	STA	ICBLL
	LDA	T_LEN+1
	STA	ICBLH
	LDA	#11
	STA	ICCOM
	LDX	#0
	JSR	CIOV
	RTS

; Print a fixed string from inline data:
;   JSR t_prints
;   DTA C'...'
;   DTA 0
; (returns with control after the terminating zero, like utilities PRINT)
t_prints:
	TSX
	INC	$101,X
	BNE	t_prints2
	INC	$102,X
t_prints2:
	LDA	$102,X
	STA	t_prints3+2
	LDY	$101,X
t_prints3:
	LDA	$FF00,Y
	BEQ	t_prints_end
	JSR	t_putc
	BPL	t_prints
t_prints_end:
	RTS

; Failure: A = actual value; T_STEP/T_SUB/T_EXP describe location
t_fail:
	STA	T_ACT
	LDA	#<t_fail_msg
	STA	T_PTR1
	LDA	#>t_fail_msg
	STA	T_PTR1+1
	LDA	#<t_fail_msg_len
	STA	T_LEN
	LDA	#>t_fail_msg_len
	STA	T_LEN+1
	JSR	t_print
	LDA	T_STEP
	JSR	t_hex
	LDA	#' '
	JSR	t_putc
	LDA	T_SUB
	JSR	t_hex
	LDA	#' '
	JSR	t_putc
	LDA	T_ACT
	JSR	t_hex
	LDA	#' '
	JSR	t_putc
	LDA	T_EXP
	JSR	t_hex
	LDA	#$9B
	JSR	t_putc
	BRK

; Success: print marker and stop simulation cleanly with BRK
t_pass:
	LDA	#<t_pass_msg
	STA	T_PTR1
	LDA	#>t_pass_msg
	STA	T_PTR1+1
	LDA	#<t_pass_msg_len
	STA	T_LEN
	LDA	#>t_pass_msg_len
	STA	T_LEN+1
	JSR	t_print
	BRK

; Check CIOV status in Y: negative status is failure
t_check_ok:
	TYA
	BMI	t_check_ok_fail
	RTS
t_check_ok_fail:
	JMP	t_fail

; Check CIOV status in Y equals T_EXP
t_check_err:
	STY	T_ACT
	LDA	T_EXP
	CMP	T_ACT
	BEQ	t_check_err_ok
	LDA	T_ACT
	JMP	t_fail
t_check_err_ok:
	RTS

; Check A equals T_EXP
t_check_a:
	STA	T_ACT
	LDA	T_EXP
	CMP	T_ACT
	BEQ	t_check_a_ok
	LDA	T_ACT
	JMP	t_fail
t_check_a_ok:
	RTS

; Compare T_LEN bytes at T_PTR1 (expected) and T_PTR2 (actual)
t_check_mem:
	LDA	T_LEN
	ORA	T_LEN+1
	BEQ	t_cm_done
t_cm_loop:
	LDY	#0
	LDA	(T_PTR1),Y
	STA	T_EXP
	LDA	(T_PTR2),Y
	CMP	T_EXP
	BNE	t_cm_fail
	INC	T_PTR1
	BNE	t_cm_inc1
	INC	T_PTR1+1
t_cm_inc1:
	INC	T_PTR2
	BNE	t_cm_inc2
	INC	T_PTR2+1
t_cm_inc2:
	LDA	T_LEN
	BNE	t_cm_declow
	DEC	T_LEN+1
t_cm_declow:
	DEC	T_LEN
	LDA	T_LEN
	ORA	T_LEN+1
	BNE	t_cm_loop
t_cm_done:
	RTS
t_cm_fail:
	JMP	t_fail

; Fill T_LEN bytes (1..255) at T_BUF with deterministic pattern based on
; on T_POS (24-bit file offset) and T_SEED; advances T_POS by T_LEN.
; pattern(pos,seed) = (seed + lo + 3*mid + 5*bank) & 0xFF
t_fill_pattern:
	LDA	T_LEN
	ORA	T_LEN+1
	BEQ	t_fp_done
	LDY	#0
t_fp_loop:
	CLC
	LDA	T_POS
	ADC	T_SEED
	STA	T_TMP
	LDA	T_POS+1
	ASL
	CLC
	ADC	T_POS+1
	CLC
	ADC	T_TMP
	STA	T_TMP
	LDA	T_POS+2
	ASL
	ASL
	CLC
	ADC	T_POS+2
	CLC
	ADC	T_TMP
	STA	T_TMP
	LDA	T_TMP
	STA	(T_BUF),Y
	INY
	INC	T_POS
	BNE	t_fp_noc0
	INC	T_POS+1
	BNE	t_fp_noc0
	INC	T_POS+2
t_fp_noc0:
	LDA	T_LEN
	BNE	t_fp_declow
	DEC	T_LEN+1
t_fp_declow:
	DEC	T_LEN
	LDA	T_LEN
	ORA	T_LEN+1
	BNE	t_fp_loop
t_fp_done:
	RTS

; Open channel: A=mode, X=channel*16, T_NAME=filename
t_open:
	STA	T_MODE
	LDA	#$FF
	STA	ICHID,X
	LDA	#3
	STA	ICCOM,X
	LDA	T_NAME
	STA	ICBAL,X
	LDA	T_NAME+1
	STA	ICBAH,X
	LDA	#0
	STA	ICBLL,X
	STA	ICBLH,X
	LDA	T_MODE
	STA	ICAX1,X
	LDA	#0
	STA	ICAX2,X
	JSR	CIOV
	RTS

; Close channel: X=channel*16
t_close:
	LDA	#12
	STA	ICCOM,X
	JSR	CIOV
	RTS

; Write: X=channel*16, T_BUF=address, T_LEN=length
t_write:
	LDA	#11
	STA	ICCOM,X
	LDA	T_BUF
	STA	ICBAL,X
	LDA	T_BUF+1
	STA	ICBAH,X
	LDA	T_LEN
	STA	ICBLL,X
	LDA	T_LEN+1
	STA	ICBLH,X
	JSR	CIOV
	RTS

; Read: X=channel*16, T_BUF=address, T_LEN=length
t_read:
	LDA	#7
	STA	ICCOM,X
	LDA	T_BUF
	STA	ICBAL,X
	LDA	T_BUF+1
	STA	ICBAH,X
	LDA	T_LEN
	STA	ICBLL,X
	LDA	T_LEN+1
	STA	ICBLH,X
	JSR	CIOV
	RTS

; XIO with filename: X=channel*16, A=command, T_NAME=filename
t_xio_name:
	STA	T_MODE
	LDA	#$FF
	STA	ICHID,X
	LDA	T_MODE
	STA	ICCOM,X
	LDA	T_NAME
	STA	ICBAL,X
	LDA	T_NAME+1
	STA	ICBAH,X
	LDA	#0
	STA	ICBLL,X
	STA	ICBLH,X
	STA	ICAX1,X
	STA	ICAX2,X
	JSR	CIOV
	RTS

; POINT: X=channel*16, T_POS=24-bit position
t_point:
	LDA	#37
	STA	ICCOM,X
	LDA	T_POS
	STA	ICAX3,X
	LDA	T_POS+1
	STA	ICAX4,X
	LDA	T_POS+2
	STA	ICAX5,X
	JSR	CIOV
	RTS

; NOTE: X=channel*16, returns position in T_POS
t_note:
	LDA	#38
	STA	ICCOM,X
	JSR	CIOV
	LDA	ICAX3,X
	STA	T_POS
	LDA	ICAX4,X
	STA	T_POS+1
	LDA	ICAX5,X
	STA	T_POS+2
	RTS

; GETLEN: X=channel*16, returns length in T_POS
t_getlen:
	LDA	#39
	STA	ICCOM,X
	JSR	CIOV
	LDA	ICAX3,X
	STA	T_POS
	LDA	ICAX4,X
	STA	T_POS+1
	LDA	ICAX5,X
	STA	T_POS+2
	RTS

; Copy filename from inline data into t_fname_buf? Not needed; tests use data labels.

t_emit_char	DTA	0
t_fail_msg	DTA	C'TEST:FAIL '
t_fail_msg_len	EQU	*-t_fail_msg
t_pass_msg	DTA	C'TEST:PASS',$9B
t_pass_msg_len	EQU	*-t_pass_msg
