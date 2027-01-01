*************************************
* Programmer API / XIO function     *
* coverage test                     *
*************************************

	ICL	"common/testlib.inc"

; Local zero-page variables (testlib uses $80-$9A;
; fixture RUNPRG uses $A0/$A1 as markers)
V_COMTAB EQU $9B	; 2 bytes: DOSVEC / COMTAB pointer
V_CMNEG  EQU $9D	; 2 bytes: COMTAB-21 (start of negative fields)
V_AUX2   EQU $9F	; XIO aux2 value
V_C0     EQU $A2	; CONVDC input bytes
V_C1     EQU $A3
V_C2     EQU $A4
V_EXP    EQU $A5	; 2 bytes expected pointer
V_CMNEXT EQU $A7	; next table pointer (2 bytes)
V_TMP    EQU $A9
V_TMP2   EQU $AA
V_STATUS EQU $AB
V_FREE   EQU $AC	; 2 bytes CHKDSK free baseline
V_CHUNKS EQU $AE
V_SEQ    EQU $AF

CHUNKS	EQU	(2*SECTOR_SIZE)/128
.if SECTOR_SIZE = 128
SECFLAG	EQU	SECTOR_SIZE
.else
SECFLAG	EQU	0
.endif

start:
	JSR	t_begin

* --- Step 1: page 7 header and COMTAB fields ---
	SETSTEP 1
	; DOSVEC ($0A/$0B) directly holds the COMTAB address
	LDA	$0A
	STA	V_COMTAB
	LDA	$0B
	STA	V_COMTAB+1

	; V_CMNEG = COMTAB - 21
	LDA	V_COMTAB
	SEC
	SBC	#21
	STA	V_CMNEG
	LDA	V_COMTAB+1
	SBC	#0
	STA	V_CMNEG+1

	; initial CHKDSK fields (sequence/random/reserved)
	JSR	do_chkdsk
	JSR	t_check_ok
	LDA	dskbuf+14
	SETEXP	$2A
	JSR	t_check_a
	LDA	dskbuf+15
	SETEXP	$A5
	JSR	t_check_a
	LDA	dskbuf+16
	SETEXP	0
	JSR	t_check_a

	; Page 7 identification and version
	LDA	$700
	SETEXP	'S'
	JSR	t_check_a
	LDA	$701
	SETEXP	$32
	JSR	t_check_a
	LDA	$703
	SETEXP	'B'
	JSR	t_check_a
	LDA	$704
	SETEXP	'W'
	JSR	t_check_a
	LDA	$705
	AND	#$F0
	SETEXP	$10
	JSR	t_check_a
	; Page 7 $70C is a JMP instruction
	LDA	$70C
	SETEXP	$4C
	JSR	t_check_a

	; LSIO at COMTAB-10 points to SIOV ($E459) after boot
	LDY	#11
	LDA	(V_CMNEG),Y
	SETEXP	$59
	JSR	t_check_a
	INY
	LDA	(V_CMNEG),Y
	SETEXP	$E4
	JSR	t_check_a

	; WRTCMD at COMTAB-2 is 'P' (no verify) after boot
	LDY	#19
	LDA	(V_CMNEG),Y
	SETEXP	'P'
	JSR	t_check_a

	; ECHOFLG at COMTAB-8 is $FF (hardcopy inactive)
	LDY	#13
	LDA	(V_CMNEG),Y
	SETEXP	$FF
	JSR	t_check_a

	; BATFLG at COMTAB-7 must be active while running from STARTUP.BAT
	LDY	#14
	LDA	(V_CMNEG),Y
	CMP	#$FF
	BNE	batflag_ok
	LDA	#0
	STA	T_EXP
	LDA	#$FF
	JMP	t_fail
batflag_ok:

	; COMTAB+0 and +3 begin with JMP instructions
	LDY	#0
	LDA	(V_COMTAB),Y
	SETEXP	$4C
	JSR	t_check_a
	LDY	#3
	LDA	(V_COMTAB),Y
	SETEXP	$4C
	JSR	t_check_a

	; TDOVER at +25 initially 0
	LDY	#25
	LDA	(V_COMTAB),Y
	SETEXP	0
	JSR	t_check_a

	; TRUN (+26) matches RUNLOC (+61) and is non-zero after loading TEST.COM
	LDY	#26
	LDA	(V_COMTAB),Y
	STA	V_TMP
	LDY	#61
	LDA	(V_COMTAB),Y
	STA	V_TMP2
	LDA	V_TMP
	CMP	V_TMP2
	BNE	runloc_bad
	LDY	#27
	LDA	(V_COMTAB),Y
	STA	V_TMP
	LDY	#62
	LDA	(V_COMTAB),Y
	CMP	V_TMP
	BNE	runloc_bad
	LDA	V_TMP
	ORA	V_TMP2
	BNE	runloc_ok
runloc_bad:
	LDA	#1
	STA	T_EXP
	LDA	#0
	JMP	t_fail
runloc_ok:

	; SMEMLO at +30 has a plausible non-zero high byte
	LDY	#31
	LDA	(V_COMTAB),Y
	CMP	#0
	BNE	smemlo_ok
	LDA	#1
	STA	T_EXP
	LDA	#0
	JMP	t_fail
smemlo_ok:

	; COMFNAM (+33) holds the command that loaded TEST.COM
	LDA	#<exp_comfnam
	STA	T_PTR1
	LDA	#>exp_comfnam
	STA	T_PTR1+1
	LDA	V_COMTAB
	CLC
	ADC	#33
	STA	T_PTR2
	LDA	V_COMTAB+1
	ADC	#0
	STA	T_PTR2+1
	LDA	#12
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_check_mem

* --- Step 2: CONVDC via page 7 vector ---
	SETSTEP 2
	LDA	#0
	STA	V_C0
	STA	V_C1
	STA	V_C2
	LDA	#<conv0
	STA	V_EXP
	LDA	#>conv0
	STA	V_EXP+1
	JSR	conv_case

	LDA	#$E7
	STA	V_C0
	LDA	#$03
	STA	V_C1
	LDA	#0
	STA	V_C2
	LDA	#<conv999
	STA	V_EXP
	LDA	#>conv999
	STA	V_EXP+1
	JSR	conv_case

	LDA	#$E8
	STA	V_C0
	LDA	#$03
	STA	V_C1
	LDA	#0
	STA	V_C2
	LDA	#<conv1000
	STA	V_EXP
	LDA	#>conv1000
	STA	V_EXP+1
	JSR	conv_case

	LDA	#$40
	STA	V_C0
	LDA	#$E2
	STA	V_C1
	LDA	#$01
	STA	V_C2
	LDA	#<conv123456
	STA	V_EXP
	LDA	#>conv123456
	STA	V_EXP+1
	JSR	conv_case

	LDA	#$FF
	STA	V_C0
	STA	V_C1
	STA	V_C2
	LDA	#<convmax
	STA	V_EXP
	LDA	#>convmax
	STA	V_EXP+1
	JSR	conv_case

* --- Step 3: TIMER/DATER vectors and file timestamps ---
	SETSTEP 3
	; default $706/$708 vectors point to the shared RTS
	LDA	$706
	STA	saved_get
	LDA	$707
	STA	saved_get+1
	LDA	saved_get
	STA	V_TMP
	LDA	saved_get+1
	STA	V_TMP+1
	LDY	#0
	LDA	(V_TMP),Y
	SETEXP	$60
	JSR	t_check_a

	LDA	$708
	STA	saved_set
	LDA	$709
	STA	saved_set+1
	LDA	saved_set
	STA	V_TMP
	LDA	saved_set+1
	STA	V_TMP+1
	LDY	#0
	LDA	(V_TMP),Y
	SETEXP	$60
	JSR	t_check_a

	; DATER/TIMER are authoritative: default SETTD/GETTD are no-ops
	LDA	#<dater_custom
	STA	T_PTR1
	LDA	#>dater_custom
	STA	T_PTR1+1
	LDA	#13
	JSR	set_comtab_time

	LDA	saved_set
	STA	call_dyn+1
	LDA	saved_set+1
	STA	call_dyn+2
	JSR	call_dyn

	; corrupt DATER/TIMER, then GETTD must not restore hidden defaults
	LDY	#13
	LDA	#$AA
	STA	(V_COMTAB),Y
	INY
	LDA	#$BB
	STA	(V_COMTAB),Y

	LDA	saved_get
	STA	call_dyn+1
	LDA	saved_get+1
	STA	call_dyn+2
	JSR	call_dyn

	LDY	#13
	LDA	(V_COMTAB),Y
	SETEXP	$AA
	JSR	t_check_a
	INY
	LDA	(V_COMTAB),Y
	SETEXP	$BB
	JSR	t_check_a

	; restore custom DATER/TIMER and create APIT1.DAT with TDOVER=0
	LDA	#<dater_custom
	STA	T_PTR1
	LDA	#>dater_custom
	STA	T_PTR1+1
	LDA	#13
	JSR	set_comtab_time

	LDY	#25
	LDA	#0
	STA	(V_COMTAB),Y
	LDA	#<api_t1
	STA	T_NAME
	LDA	#>api_t1
	STA	T_NAME+1
	LDA	#<t1_data
	STA	T_BUF
	LDA	#>t1_data
	STA	T_BUF+1
	JSR	create_tfile

	LDA	#<name_t1
	STA	T_PTR1
	LDA	#>name_t1
	STA	T_PTR1+1
	LDA	#<time_t1
	STA	T_PTR2
	LDA	#>time_t1
	STA	T_PTR2+1
	JSR	find_raw_entry

	; write close refreshes DATER/TIMER timestamp
	LDA	#<close_time
	STA	T_PTR1
	LDA	#>close_time
	STA	T_PTR1+1
	LDA	#13
	JSR	set_comtab_time

	LDA	#<api_t1
	STA	T_NAME
	LDA	#>api_t1
	STA	T_NAME+1
	LDA	#12
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<t1_data
	STA	T_BUF
	LDA	#>t1_data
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

	LDA	#<name_t1
	STA	T_PTR1
	LDA	#>name_t1
	STA	T_PTR1+1
	LDA	#<close_time
	STA	T_PTR2
	LDA	#>close_time
	STA	T_PTR2+1
	JSR	find_raw_entry

	; read-only close must leave the timestamp untouched
	LDA	#<ro_time
	STA	T_PTR1
	LDA	#>ro_time
	STA	T_PTR1+1
	LDA	#13
	JSR	set_comtab_time

	LDA	#<api_t1
	STA	T_NAME
	LDA	#>api_t1
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	LDA	#<name_t1
	STA	T_PTR1
	LDA	#>name_t1
	STA	T_PTR1+1
	LDA	#<close_time
	STA	T_PTR2
	LDA	#>close_time
	STA	T_PTR2+1
	JSR	find_raw_entry

	; create APIT2.DAT with TDOVER=$FF and verify ODATER/OTIMER
	LDA	#<odater_custom
	STA	T_PTR1
	LDA	#>odater_custom
	STA	T_PTR1+1
	LDA	#19
	JSR	set_comtab_time
	LDY	#25
	LDA	#$FF
	STA	(V_COMTAB),Y

	LDA	#<api_t2
	STA	T_NAME
	LDA	#>api_t2
	STA	T_NAME+1
	LDA	#<t2_data
	STA	T_BUF
	LDA	#>t2_data
	STA	T_BUF+1
	JSR	create_tfile

	LDY	#25
	LDA	#0
	STA	(V_COMTAB),Y

	LDA	#<name_t2
	STA	T_PTR1
	LDA	#>name_t2
	STA	T_PTR1+1
	LDA	#<time_t2
	STA	T_PTR2
	LDA	#>time_t2
	STA	T_PTR2+1
	JSR	find_raw_entry

	; write close also refreshes ODATER/OTIMER when TDOVER is set
	LDA	#<odater_close
	STA	T_PTR1
	LDA	#>odater_close
	STA	T_PTR1+1
	LDA	#19
	JSR	set_comtab_time
	LDY	#25
	LDA	#$FF
	STA	(V_COMTAB),Y

	LDA	#<api_t2
	STA	T_NAME
	LDA	#>api_t2
	STA	T_NAME+1
	LDA	#12
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<t2_data
	STA	T_BUF
	LDA	#>t2_data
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

	LDY	#25
	LDA	#0
	STA	(V_COMTAB),Y

	LDA	#<name_t2
	STA	T_PTR1
	LDA	#>name_t2
	STA	T_PTR1+1
	LDA	#<time_t2_close
	STA	T_PTR2
	LDA	#>time_t2_close
	STA	T_PTR2+1
	JSR	find_raw_entry

	; fake GETTD hook proves SDATER calls the vector on create/close
	LDA	#0
	STA	hook_count
	LDA	#<hook_create
	STA	T_PTR1
	LDA	#>hook_create
	STA	T_PTR1+1
	JSR	load_hook_time

	LDA	#<fake_gettd
	STA	$706
	LDA	#>fake_gettd
	STA	$707

	LDY	#25
	LDA	#0
	STA	(V_COMTAB),Y
	LDA	#<api_t3
	STA	T_NAME
	LDA	#>api_t3
	STA	T_NAME+1
	LDA	#<t3_data
	STA	T_BUF
	LDA	#>t3_data
	STA	T_BUF+1
	JSR	create_tfile

	LDA	hook_count
	SETEXP	2
	JSR	t_check_a
	LDA	#<name_t3
	STA	T_PTR1
	LDA	#>name_t3
	STA	T_PTR1+1
	LDA	#<time_hook_create
	STA	T_PTR2
	LDA	#>time_hook_create
	STA	T_PTR2+1
	JSR	find_raw_entry

	LDA	#<hook_update
	STA	T_PTR1
	LDA	#>hook_update
	STA	T_PTR1+1
	JSR	load_hook_time

	LDA	#<api_t3
	STA	T_NAME
	LDA	#>api_t3
	STA	T_NAME+1
	LDA	#12
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<t3_data
	STA	T_BUF
	LDA	#>t3_data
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

	LDA	hook_count
	SETEXP	3
	JSR	t_check_a
	LDA	#<name_t3
	STA	T_PTR1
	LDA	#>name_t3
	STA	T_PTR1+1
	LDA	#<time_hook_update
	STA	T_PTR2
	LDA	#>time_hook_update
	STA	T_PTR2+1
	JSR	find_raw_entry

	; read-only close must not call GETTD or change the timestamp
	LDA	#<hook_readonly
	STA	T_PTR1
	LDA	#>hook_readonly
	STA	T_PTR1+1
	JSR	load_hook_time

	LDA	#<api_t3
	STA	T_NAME
	LDA	#>api_t3
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	LDA	hook_count
	SETEXP	3
	JSR	t_check_a
	LDA	#<name_t3
	STA	T_PTR1
	LDA	#>name_t3
	STA	T_PTR1+1
	LDA	#<time_hook_update
	STA	T_PTR2
	LDA	#>time_hook_update
	STA	T_PTR2+1
	JSR	find_raw_entry

	; restore original vectors
	LDA	saved_get
	STA	$706
	LDA	saved_get+1
	STA	$707
	LDA	saved_set
	STA	$708
	LDA	saved_set+1
	STA	$709

	; remove temporary hook test file
	LDA	#<api_t3
	STA	T_NAME
	LDA	#>api_t3
	STA	T_NAME+1
	LDA	#33
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok

* --- Step 4: CRNAME direct calls and BUFOFF/COMFNAM ---
	SETSTEP 4
	LDA	#<crname1
	STA	T_PTR1
	LDA	#>crname1
	STA	T_PTR1+1
	JSR	do_crname
	LDA	#<exp_crname1
	STA	T_PTR1
	LDA	#>exp_crname1
	STA	T_PTR1+1
	LDA	#12
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	check_comfnam
	LDY	#10
	LDA	(V_COMTAB),Y
	SETEXP	8
	JSR	t_check_a

	LDA	#<crname2
	STA	T_PTR1
	LDA	#>crname2
	STA	T_PTR1+1
	JSR	do_crname
	LDA	#<exp_crname2
	STA	T_PTR1
	LDA	#>exp_crname2
	STA	T_PTR1+1
	LDA	#16
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	check_comfnam
	LDY	#10
	LDA	(V_COMTAB),Y
	SETEXP	15
	JSR	t_check_a

	LDA	#<crname3
	STA	T_PTR1
	LDA	#>crname3
	STA	T_PTR1+1
	JSR	do_crname
	LDA	#<exp_crname3
	STA	T_PTR1
	LDA	#>exp_crname3
	STA	T_PTR1+1
	LDA	#8
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	check_comfnam
	LDY	#10
	LDA	(V_COMTAB),Y
	SETEXP	9
	JSR	t_check_a

* --- Step 5: XIO 40 LOAD/RUN, TRUN/RUNLOC ---
	SETSTEP 5
	; clear fixture markers
	LDA	#0
	STA	$A0
	STA	$A1

	; load-only aux2=128
	LDA	#<runprg
	STA	T_NAME
	LDA	#>runprg
	STA	T_NAME+1
	LDA	#128
	STA	V_AUX2
	LDX	#$20
	JSR	do_xio40
	JSR	t_check_ok
	LDA	$A0
	SETEXP	0
	JSR	t_check_a
	LDA	$A1
	SETEXP	0
	JSR	t_check_a
	JSR	check_trun_2000

	; run aux2=0 (executes INIT then RUN routine; routine returns)
	LDA	#<runprg
	STA	T_NAME
	LDA	#>runprg
	STA	T_NAME+1
	LDA	#0
	STA	V_AUX2
	LDX	#$10
	JSR	do_xio40
	JSR	t_check_ok
	LDA	$A0
	SETEXP	$5A
	JSR	t_check_a
	LDA	$A1
	SETEXP	$77
	JSR	t_check_a
	JSR	check_trun_2000

	; non-binary file returns NOTBIN
	LDA	#<plainname
	STA	T_NAME
	LDA	#>plainname
	STA	T_NAME+1
	LDA	#128
	STA	V_AUX2
	LDX	#$20
	JSR	do_xio40
	SETEXP	NOTBIN
	JSR	t_check_err

* --- Step 6: direct DIVIO/XDIVIO hardcopy ---
	SETSTEP 6
	LDA	#<hcopy_comfnam
	STA	T_PTR1
	LDA	#>hcopy_comfnam
	STA	T_PTR1+1
	JSR	set_comfnam

	; call DIVIO with Y=0
	LDY	#6
	LDA	(V_COMTAB),Y
	STA	call_dyn+1
	INY
	LDA	(V_COMTAB),Y
	STA	call_dyn+2
	LDY	#0
	JSR	call_dyn
	JSR	t_check_ok

	; ECHOFLG must now be active (!= $FF)
	LDY	#13
	LDA	(V_CMNEG),Y
	CMP	#$FF
	BNE	hcopy_active
	LDA	#0
	STA	T_EXP
	LDA	#$FF
	JMP	t_fail
hcopy_active:

	; characters go through redirected E: into APIHCP.TXT
	LDA	#'H'
	JSR	t_putc
	LDA	#'C'
	JSR	t_putc
	LDA	#'P'
	JSR	t_putc
	LDA	#'Y'
	JSR	t_putc

	; call XDIVIO with Y=0
	LDY	#8
	LDA	(V_COMTAB),Y
	STA	call_dyn+1
	INY
	LDA	(V_COMTAB),Y
	STA	call_dyn+2
	LDY	#0
	JSR	call_dyn
	JSR	t_check_ok

	; ECHOFLG back to $FF
	LDY	#13
	LDA	(V_CMNEG),Y
	SETEXP	$FF
	JSR	t_check_a

* --- Step 7: XIO 47 CHKDSK 17-byte result and free count changes ---
	SETSTEP 7
	JSR	do_chkdsk
	JSR	t_check_ok
	LDA	dskbuf
	SETEXP	$20
	JSR	t_check_a
	LDA	dskbuf+1
	SETEXP	SECFLAG
	JSR	t_check_a
	LDA	dskbuf+2
	SETEXP	<DISK_SECTORS
	JSR	t_check_a
	LDA	dskbuf+3
	SETEXP	>DISK_SECTORS
	JSR	t_check_a
	; volume
	LDA	#<exp_volume
	STA	T_PTR1
	LDA	#>exp_volume
	STA	T_PTR1+1
	LDA	#<(dskbuf+6)
	STA	T_PTR2
	LDA	#>(dskbuf+6)
	STA	T_PTR2+1
	LDA	#8
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_check_mem
	LDA	dskbuf+15
	SETEXP	$A5
	JSR	t_check_a
	LDA	dskbuf+16
	SETEXP	0
	JSR	t_check_a
	LDA	dskbuf+14
	STA	V_SEQ

	LDA	dskbuf+4
	STA	V_FREE
	LDA	dskbuf+5
	STA	V_FREE+1

	; create 2-sector file: uses 2 data + 1 map sector
	LDA	#<chkfname
	STA	T_NAME
	LDA	#>chkfname
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDA	#$5C
	STA	T_SEED
	LDA	#CHUNKS
	STA	V_CHUNKS
chkf_loop:
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#128
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_fill_pattern
	LDA	#128
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_write
	JSR	t_check_ok
	DEC	V_CHUNKS
	BNE	chkf_loop
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	JSR	do_chkdsk
	JSR	t_check_ok
	JSR	check_seq_changed
	; free == baseline - 3
	LDA	V_FREE
	SEC
	SBC	#3
	STA	V_TMP
	LDA	V_FREE+1
	SBC	#0
	STA	V_TMP2
	JSR	check_dsk_free
	LDA	dskbuf+15
	SETEXP	$A5
	JSR	t_check_a
	LDA	dskbuf+16
	SETEXP	0
	JSR	t_check_a

	; delete CHKF.DAT and verify free count restored
	LDA	#<chkfname
	STA	T_NAME
	LDA	#>chkfname
	STA	T_NAME+1
	LDA	#33
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok

	JSR	do_chkdsk
	JSR	t_check_ok
	JSR	check_seq_changed
	LDA	V_FREE
	STA	V_TMP
	LDA	V_FREE+1
	STA	V_TMP2
	JSR	check_dsk_free

	; in-place update without sector allocation must also change sequence
	; create one-sector CHKF.DAT again
	LDA	#<chkfname
	STA	T_NAME
	LDA	#>chkfname
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<seqdata
	STA	T_BUF
	LDA	#>seqdata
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

	JSR	do_chkdsk
	JSR	t_check_ok
	JSR	check_seq_changed

	; overwrite 4 bytes in place in update mode (same allocated sector)
	LDA	#<chkfname
	STA	T_NAME
	LDA	#>chkfname
	STA	T_NAME+1
	LDA	#12
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<seqdata
	STA	T_BUF
	LDA	#>seqdata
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

	JSR	do_chkdsk
	JSR	t_check_ok
	JSR	check_seq_changed

	; clean up temporary file and confirm free count restored
	LDA	#<chkfname
	STA	T_NAME
	LDA	#>chkfname
	STA	T_NAME+1
	LDA	#33
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok
	JSR	do_chkdsk
	JSR	t_check_ok
	JSR	check_dsk_free

* --- Step 8: POINT past EOF error and invalid XIO command ---
	SETSTEP 8
	LDA	#<pointname
	STA	T_NAME
	LDA	#>pointname
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok

	; file is 8 bytes; POINT to 9 fails PDLERR in read-only mode
	LDA	#9
	STA	T_POS
	LDA	#0
	STA	T_POS+1
	STA	T_POS+2
	LDX	#$10
	JSR	t_point
	SETEXP	PDLERR
	JSR	t_check_err

	; bank >= $80 also fails PDLERR
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	LDA	#$80
	STA	T_POS+2
	LDX	#$10
	JSR	t_point
	SETEXP	PDLERR
	JSR	t_check_err

	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	; invalid XIO command 50 -> DINVCM
	LDA	#<pointname
	STA	T_NAME
	LDA	#>pointname
	STA	T_NAME+1
	LDA	#50
	LDX	#$20
	JSR	t_xio_name
	SETEXP	DINVCM
	JSR	t_check_err

	; invalid open mode 5 -> DINVCM
	LDA	#<pointname
	STA	T_NAME
	LDA	#>pointname
	STA	T_NAME+1
	LDA	#5
	LDX	#$20
	JSR	t_open
	SETEXP	DINVCM
	JSR	t_check_err

	; wildcard used to create new file -> FATLIO (163)
	LDA	#<wildcard
	STA	T_NAME
	LDA	#>wildcard
	STA	T_NAME+1
	LDA	#8
	LDX	#$20
	JSR	t_open
	SETEXP	FATLIO
	JSR	t_check_err

	; filename /A with mode 8 acts like append (mode 9)
	LDA	#<appa_name
	STA	T_NAME
	LDA	#>appa_name
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<appa_base
	STA	T_BUF
	LDA	#>appa_base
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

	LDA	#<appa_append
	STA	T_NAME
	LDA	#>appa_append
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<appa_new
	STA	T_BUF
	LDA	#>appa_new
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

	; create APIDIR and try to replace it with a file -> FEXIST (151)
	LDA	#<apidir
	STA	T_NAME
	LDA	#>apidir
	STA	T_NAME+1
	LDA	#42
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok
	LDA	#<apidir
	STA	T_NAME
	LDA	#>apidir
	STA	T_NAME+1
	LDA	#8
	LDX	#$20
	JSR	t_open
	SETEXP	FEXIST
	JSR	t_check_err

	JMP	t_pass

* ---------------- helpers ----------------

; call_dyn: patched JMP target
call_dyn:
	JMP	$FFFF

; CONVDC helper using V_C0..V_C2 and V_EXP
conv_case:
	LDY	#15		; DECIN at COMTAB-6 (V_CMNEG+15)
	LDA	V_C0
	STA	(V_CMNEG),Y
	INY
	LDA	V_C1
	STA	(V_CMNEG),Y
	INY
	LDA	V_C2
	STA	(V_CMNEG),Y

	LDA	$70A
	STA	call_dyn+1
	LDA	$70B
	STA	call_dyn+2
	JSR	call_dyn

	; DECOUT at COMTAB-19 (V_CMNEG+2)
	LDA	V_CMNEG
	CLC
	ADC	#2
	STA	T_PTR2
	LDA	V_CMNEG+1
	ADC	#0
	STA	T_PTR2+1
	LDA	V_EXP
	STA	T_PTR1
	LDA	V_EXP+1
	STA	T_PTR1+1
	LDA	#8
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JMP	t_check_mem

; copy 6-byte time at T_PTR1 to COMTAB+A (A=13 or 19)
set_comtab_time:
	CLC
	ADC	V_COMTAB
	STA	V_TMP
	LDA	V_COMTAB+1
	ADC	#0
	STA	V_TMP+1
	LDY	#5
sct_loop:
	LDA	(T_PTR1),Y
	STA	(V_TMP),Y
	DEY
	BPL	sct_loop
	RTS

; copy 6-byte time at T_PTR1 to hook_time
load_hook_time:
	LDY	#5
lht_loop:
	LDA	(T_PTR1),Y
	STA	hook_time,Y
	DEY
	BPL	lht_loop
	RTS

; fake GETTD: update DATER/TIMER from hook_time and count calls
fake_gettd:
	LDA	hook_count
	CLC
	ADC	#1
	STA	hook_count
	LDY	#13
	LDX	#0
fg_loop:
	LDA	hook_time,X
	STA	(V_COMTAB),Y
	INX
	INY
	CPX	#6
	BNE	fg_loop
	RTS

; create 2-byte file: T_NAME, T_BUF point to name/data
create_tfile:
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#2
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_write
	JSR	t_check_ok
	LDX	#$10
	JMP	t_close

; find raw directory entry: T_PTR1=11-byte name, T_PTR2=6-byte time
find_raw_entry:
	LDY	#0
copy_scan_name:
	LDA	(T_PTR1),Y
	STA	scan_name,Y
	INY
	CPY	#11
	BNE	copy_scan_name
	LDY	#0
copy_scan_time:
	LDA	(T_PTR2),Y
	STA	scan_time,Y
	INY
	CPY	#6
	BNE	copy_scan_time

	LDA	#<rootname
	STA	T_NAME
	LDA	#>rootname
	STA	T_NAME+1
	LDA	#$14		; read-only + path direct (+16)
	LDX	#$60
	JSR	t_open
	JSR	t_check_ok

	; POINT to first directory block
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDX	#$60
	JSR	t_point
	JSR	t_check_ok

scan_loop:
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#23
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$60
	JSR	t_read
	STY	V_STATUS
	TYA
	BPL	scan_read_ok
	CPY	#EOFERR
	BEQ	scan_not_found
	LDY	V_STATUS
	SETEXP	EOFERR
	JMP	t_check_err
scan_not_found:
	LDA	#0
	STA	T_ACT
	LDA	#1
	STA	T_EXP
	LDA	#0
	JMP	t_fail
scan_read_ok:
	; active entry? (used bit set, erased bit clear)
	LDA	buf
	AND	#$18
	CMP	#$08
	BNE	scan_next

	LDY	#0
scan_cmp_name:
	LDA	buf+6,Y
	CMP	scan_name,Y
	BNE	scan_next
	INY
	CPY	#11
	BNE	scan_cmp_name

	; found: verify time
	LDA	#<scan_time
	STA	T_PTR1
	LDA	#>scan_time
	STA	T_PTR1+1
	LDA	#<(buf+17)
	STA	T_PTR2
	LDA	#>(buf+17)
	STA	T_PTR2+1
	LDA	#6
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_check_mem

	LDX	#$60
	JSR	t_close
	JSR	t_check_ok
	RTS

scan_next:
	JMP	scan_loop

; copy input string at T_PTR1 into LBUF, reset BUFOFF, call CRNAME
do_crname:
	LDA	V_COMTAB
	CLC
	ADC	#63
	STA	T_PTR2
	LDA	V_COMTAB+1
	ADC	#0
	STA	T_PTR2+1
	LDY	#0
lbuf_copy:
	LDA	(T_PTR1),Y
	STA	(T_PTR2),Y
	CMP	#$9B
	BEQ	lbuf_copied
	INY
	BNE	lbuf_copy
lbuf_copied:
	LDY	#10
	LDA	#0
	STA	(V_COMTAB),Y

	; call the JMP at COMTAB+3
	LDA	V_COMTAB
	CLC
	ADC	#3
	STA	call_dyn+1
	LDA	V_COMTAB+1
	ADC	#0
	STA	call_dyn+2
	JMP	call_dyn

; compare COMFNAM (COMTAB+33) with T_PTR1/T_LEN
check_comfnam:
	LDA	V_COMTAB
	CLC
	ADC	#33
	STA	T_PTR2
	LDA	V_COMTAB+1
	ADC	#0
	STA	T_PTR2+1
	JMP	t_check_mem

; copy T_PTR1 string into COMFNAM (+33) until $9B
set_comfnam:
	LDA	V_COMTAB
	CLC
	ADC	#33
	STA	T_PTR2
	LDA	V_COMTAB+1
	ADC	#0
	STA	T_PTR2+1
	LDY	#0
comf_copy:
	LDA	(T_PTR1),Y
	STA	(T_PTR2),Y
	CMP	#$9B
	BEQ	comf_done
	INY
	BNE	comf_copy
comf_done:
	RTS

; XIO 40 helper: X=channel*16, T_NAME, V_AUX2
do_xio40:
	LDA	#$FF
	STA	ICHID,X
	LDA	#40
	STA	ICCOM,X
	LDA	T_NAME
	STA	ICBAL,X
	LDA	T_NAME+1
	STA	ICBAH,X
	LDA	#0
	STA	ICBLL,X
	STA	ICBLH,X
	LDA	#4
	STA	ICAX1,X
	LDA	V_AUX2
	STA	ICAX2,X
	JSR	CIOV
	RTS

; verify TRUN and RUNLOC are both $2000
check_trun_2000:
	LDY	#26
	LDA	(V_COMTAB),Y
	SETEXP	$00
	JSR	t_check_a
	INY
	LDA	(V_COMTAB),Y
	SETEXP	$20
	JSR	t_check_a
	LDY	#61
	LDA	(V_COMTAB),Y
	SETEXP	$00
	JSR	t_check_a
	INY
	LDA	(V_COMTAB),Y
	SETEXP	$20
	JSR	t_check_a
	RTS

; XIO 47 CHKDSK on closed channel 3 ($30)
do_chkdsk:
	LDX	#$30
	LDA	#$FF
	STA	ICHID,X
	LDA	#47
	STA	ICCOM,X
	LDA	#<d1name
	STA	ICBAL,X
	LDA	#>d1name
	STA	ICBAH,X
	LDA	#<dskbuf
	STA	ICBLL,X
	LDA	#>dskbuf
	STA	ICBLH,X
	JSR	CIOV
	RTS

; compare CHKDSK free (dskbuf+4/5) with V_TMP/V_TMP2
check_dsk_free:
	LDA	V_TMP
	STA	T_EXP
	LDA	dskbuf+4
	CMP	T_EXP
	BNE	free_fail
	LDA	V_TMP2
	STA	T_EXP
	LDA	dskbuf+5
	CMP	T_EXP
	BNE	free_fail
	RTS
free_fail:
	JMP	t_fail

; verify CHKDSK sequence byte changed and update saved value
check_seq_changed:
	LDA	dskbuf+14
	CMP	V_SEQ
	BNE	seq_ok
	STA	T_EXP
	LDA	dskbuf+14
	JMP	t_fail
seq_ok:
	LDA	dskbuf+14
	STA	V_SEQ
	RTS

* ---------------- data ----------------
d1name	DTA	C'D1:',$9B
rootname DTA	C'D1:',$9B
exp_comfnam DTA C'D1:TEST.COM',$9B
dater_custom DTA 15,6,99,12,34,56
odater_custom DTA 1,2,3,4,5,6
conv0	DTA	C'       0'
conv999	DTA	C'     999'
conv1000	DTA	C'    1000'
conv123456 DTA	C'  123456'
convmax	DTA	C'16777215'
api_t1	DTA	C'D1:APIT1.DAT',$9B
api_t2	DTA	C'D1:APIT2.DAT',$9B
api_t3	DTA	C'D1:APIT3.DAT',$9B
t1_data	DTA	C'T1'
t2_data	DTA	C'T2'
t3_data	DTA	C'T3'
seqdata	DTA	C'WXYZ'
name_t1	DTA	C'APIT1   DAT'
name_t2	DTA	C'APIT2   DAT'
name_t3	DTA	C'APIT3   DAT'
time_t1	DTA	15,6,99,12,34,56
time_t2	DTA	1,2,3,4,5,6
time_t2_close	DTA	2,3,4,5,6,7
time_hook_create	DTA	20,10,102,15,20,25
time_hook_update	DTA	21,11,103,16,21,26
close_time	DTA	16,7,100,13,35,57
ro_time	DTA	17,8,101,14,36,58
odater_close	DTA	2,3,4,5,6,7
hook_create	DTA	20,10,102,15,20,25
hook_update	DTA	21,11,103,16,21,26
hook_readonly	DTA	22,12,104,17,22,27
crname1	DTA	C'FILE.TXT ARG',$9B
exp_crname1 DTA C'D1:FILE.TXT',$9B
crname2	DTA	C'D2:DIR>NAME.EXT REST',$9B
exp_crname2 DTA C'D2:DIR>NAME.EXT',$9B
crname3	DTA	C'  D1:>DIR TAIL',$9B
exp_crname3 DTA C'D1:>DIR',$9B
runprg	DTA	C'D1:RUNPRG.COM',$9B
plainname DTA	C'D1:PLAIN.DAT',$9B
hcopy_comfnam DTA C'D1:APIHCP.TXT',$9B
chkfname DTA	C'D1:CHKF.DAT',$9B
pointname DTA	C'D1:POINT.DAT',$9B
wildcard DTA	C'D1:*.TMP',$9B
appa_name DTA C'D1:APPA.DAT',$9B
appa_append DTA C'D1:APPA.DAT/A',$9B
appa_base DTA	C'BASE'
appa_new DTA	C'NEW'
apidir	DTA	C'D1:APIDIR',$9B
exp_volume DTA	C'APIVOL  '
buf	.ds	128
dskbuf	.ds	32
scan_name .ds	11
scan_time .ds	6
saved_get .ds	2
saved_set .ds	2
hook_time .ds	6
hook_time_end
hook_count .ds	1

	RUN	start
