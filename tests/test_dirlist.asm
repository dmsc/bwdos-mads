*************************************
* Directory listing / direct dir    *
* access API coverage test          *
*************************************

	ICL	"common/testlib.inc"

; Local zero-page variables
V_LISTLEN EQU $9B	; 2 bytes collected listing length
V_REM    EQU $9D	; 2 bytes search remaining
V_SCAN   EQU $9F	; 2 bytes search pointer
V_NEEDLE EQU $A1	; 2 bytes needle pointer
V_NEEDLEN EQU $A3
V_STATUS EQU $A4
V_CHAN   EQU $A5
V_AUX1   EQU $A6
V_AUX2   EQU $A7
V_TMP    EQU $A8

.MACRO EXPECT_STR LBL,LEN
	LDA	#<:LBL
	STA	T_PTR1
	LDA	#>:LBL
	STA	T_PTR1+1
	LDA	#:LEN
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	expect_contains
.MEND

start:
	JSR	t_begin

* --- Step 1: mode 6 short listing (aux2<128), wildcard, one-at-a-time ---
	SETSTEP 1
	LDA	#<wild
	STA	T_NAME
	LDA	#>wild
	STA	T_NAME+1
	LDA	#6
	STA	V_AUX1
	LDA	#0
	STA	V_AUX2
	LDX	#$10
	JSR	open_aux
	JSR	t_check_ok

	; second directory listing must fail TMOF
	LDA	#<wild
	STA	T_NAME
	LDA	#>wild
	STA	T_NAME+1
	LDA	#6
	STA	V_AUX1
	LDA	#0
	STA	V_AUX2
	LDX	#$20
	JSR	open_aux
	SETEXP	TMOF
	JSR	t_check_err

	; collect byte-at-a-time listing to EOF
	LDX	#$10
	JSR	read_listing
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	; verify short listing fragments
	EXPECT_STR short_startup, 18
	EXPECT_STR short_alpha, 18
	EXPECT_STR short_prot, 18
	EXPECT_STR short_beta, 18
	EXPECT_STR short_big, 18
	EXPECT_STR short_dira, 18
	EXPECT_STR short_free, 14

* --- Step 2: mode 6 long listing (aux2=128) ---
	SETSTEP 2
	LDA	#<wild
	STA	T_NAME
	LDA	#>wild
	STA	T_NAME+1
	LDA	#6
	STA	V_AUX1
	LDA	#128
	STA	V_AUX2
	LDX	#$10
	JSR	open_aux
	JSR	t_check_ok
	LDX	#$10
	JSR	read_listing
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	EXPECT_STR long_volume, 20
	EXPECT_STR long_dir, 20
	EXPECT_STR long_beta, 36
	EXPECT_STR long_dir_marker, 23
	EXPECT_STR long_free, 14

* --- Step 3: direct directory access by filename (+32) ---
	SETSTEP 3
	; open DIRA raw read-only +32 (mode 4+32 = $24)
	LDA	#<dira
	STA	T_NAME
	LDA	#>dira
	STA	T_NAME+1
	LDA	#$24
	STA	V_AUX1
	LDA	#0
	STA	V_AUX2
	LDX	#$10
	JSR	open_aux
	JSR	t_check_ok

	; default position 23 -> first entry A.DAT
	LDX	#$10
	JSR	read_raw23
	LDA	buf
	SETEXP	$08
	JSR	t_check_a
	LDA	buf+6
	SETEXP	'A'
	JSR	t_check_a
	LDA	buf+7
	SETEXP	' '
	JSR	t_check_a
	LDA	buf+14
	SETEXP	'D'
	JSR	t_check_a
	LDA	buf+15
	SETEXP	'A'
	JSR	t_check_a
	LDA	buf+16
	SETEXP	'T'
	JSR	t_check_a

	; POINT 0 -> pseudo-entry with parent map, dir length, name
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDX	#$10
	JSR	t_point
	JSR	t_check_ok
	LDX	#$10
	JSR	read_raw23
	LDA	buf
	SETEXP	$28
	JSR	t_check_a
	LDA	buf+1
	ORA	buf+2
	BNE	pseudo_parent_ok
	LDA	#1
	STA	T_EXP
	LDA	#0
	JMP	t_fail
pseudo_parent_ok:
	LDA	buf+3
	SETEXP	69
	JSR	t_check_a
	LDA	buf+4
	SETEXP	0
	JSR	t_check_a
	LDA	buf+6
	SETEXP	'D'
	JSR	t_check_a
	LDA	buf+7
	SETEXP	'I'
	JSR	t_check_a
	LDA	buf+8
	SETEXP	'R'
	JSR	t_check_a
	LDA	buf+9
	SETEXP	'A'
	JSR	t_check_a

	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

* --- Step 4: direct directory access by path (+16), nested path ---
	SETSTEP 4
	; path >DIRA>SUB, filename IGNORED is ignored
	LDA	#<subpath
	STA	T_NAME
	LDA	#>subpath
	STA	T_NAME+1
	LDA	#$14
	STA	V_AUX1
	LDA	#0
	STA	V_AUX2
	LDX	#$10
	JSR	open_aux
	JSR	t_check_ok

	; first entry B.DAT
	LDX	#$10
	JSR	read_raw23
	LDA	buf
	SETEXP	$08
	JSR	t_check_a
	LDA	buf+6
	SETEXP	'B'
	JSR	t_check_a
	LDA	buf+7
	SETEXP	' '
	JSR	t_check_a
	LDA	buf+14
	SETEXP	'D'
	JSR	t_check_a
	LDA	buf+15
	SETEXP	'A'
	JSR	t_check_a
	LDA	buf+16
	SETEXP	'T'
	JSR	t_check_a

	; POINT 0 pseudo-entry for SUB
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDX	#$10
	JSR	t_point
	JSR	t_check_ok
	LDX	#$10
	JSR	read_raw23
	LDA	buf
	SETEXP	$28
	JSR	t_check_a
	LDA	buf+1
	ORA	buf+2
	BNE	sub_parent_ok
	LDA	#1
	STA	T_EXP
	LDA	#0
	JMP	t_fail
sub_parent_ok:
	LDA	buf+3
	SETEXP	46
	JSR	t_check_a
	LDA	buf+6
	SETEXP	'S'
	JSR	t_check_a
	LDA	buf+7
	SETEXP	'U'
	JSR	t_check_a
	LDA	buf+8
	SETEXP	'B'
	JSR	t_check_a
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

* --- Step 5: direct open creates missing directories in mode 12 ---
	SETSTEP 5
	; +32 filename direct creates NEWDIR
	LDA	#<newdir
	STA	T_NAME
	LDA	#>newdir
	STA	T_NAME+1
	LDA	#$2C
	STA	V_AUX1
	LDA	#0
	STA	V_AUX2
	LDX	#$10
	JSR	open_aux
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	; reopen NEWDIR read-only +32, inspect pseudo
	LDA	#<newdir
	STA	T_NAME
	LDA	#>newdir
	STA	T_NAME+1
	LDA	#$24
	STA	V_AUX1
	LDA	#0
	STA	V_AUX2
	LDX	#$10
	JSR	open_aux
	JSR	t_check_ok
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDX	#$10
	JSR	t_point
	JSR	t_check_ok
	LDX	#$10
	JSR	read_raw23
	LDA	buf
	SETEXP	$28
	JSR	t_check_a
	LDA	buf+3
	SETEXP	23
	JSR	t_check_a
	LDA	buf+6
	SETEXP	'N'
	JSR	t_check_a
	LDA	buf+7
	SETEXP	'E'
	JSR	t_check_a
	LDA	buf+8
	SETEXP	'W'
	JSR	t_check_a
	LDA	buf+9
	SETEXP	'D'
	JSR	t_check_a
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	; mode 8 +32 direct open also creates missing directory (NEW8)
	LDA	#<new8
	STA	T_NAME
	LDA	#>new8
	STA	T_NAME+1
	LDA	#$28
	STA	V_AUX1
	LDA	#0
	STA	V_AUX2
	LDX	#$10
	JSR	open_aux
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

* --- Step 6: relative parent path (<) with CWD ---
	SETSTEP 6
	LDA	#<cwd_sub
	STA	T_NAME
	LDA	#>cwd_sub
	STA	T_NAME+1
	LDA	#44
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok

	; from DIRA>SUB, <A.DAT resolves to DIRA/A.DAT
	LDA	#<parent_file
	STA	T_NAME
	LDA	#>parent_file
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
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok
	LDA	buf
	SETEXP	'A'
	JSR	t_check_a
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	; restore root CWD
	LDA	#<cwd_root
	STA	T_NAME
	LDA	#>cwd_root
	STA	T_NAME+1
	LDA	#44
	LDX	#$20
	JSR	t_xio_name
	JSR	t_check_ok

	JMP	t_pass

* ---------------- helpers ----------------

; open with aux1/aux2: X=channel*16, T_NAME, V_AUX1/V_AUX2
open_aux:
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
	LDA	V_AUX1
	STA	ICAX1,X
	LDA	V_AUX2
	STA	ICAX2,X
	JSR	CIOV
	RTS

; read 23 bytes into buf on channel X and check status
read_raw23:
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#23
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_read
	JMP	t_check_ok

; collect directory listing one byte at a time until EOFERR
read_listing:
	STX	V_CHAN
	LDA	#0
	STA	V_LISTLEN
	STA	V_LISTLEN+1
	LDA	#<listbuf
	STA	V_SCAN
	LDA	#>listbuf
	STA	V_SCAN+1
list_loop:
	LDA	V_LISTLEN+1
	CMP	#2		; allow up to 511 bytes
	BCC	list_room
	LDA	#0
	STA	T_EXP
	LDA	#$FF
	JMP	t_fail
list_room:
	LDA	V_SCAN
	STA	T_BUF
	LDA	V_SCAN+1
	STA	T_BUF+1
	LDA	#1
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	V_CHAN
	JSR	t_read
	STY	V_STATUS
	TYA
	BPL	list_got
	CPY	#EOFERR
	BEQ	list_done
	LDY	V_STATUS
	SETEXP	EOFERR
	JMP	t_check_err
list_got:
	INC	V_SCAN
	BNE	list_noc1
	INC	V_SCAN+1
list_noc1:
	INC	V_LISTLEN
	BNE	list_noc2
	INC	V_LISTLEN+1
list_noc2:
	JMP	list_loop
list_done:
	RTS

; search collected listbuf for needle at T_PTR1/T_LEN; fail if not found
expect_contains:
	LDA	T_PTR1
	STA	V_NEEDLE
	LDA	T_PTR1+1
	STA	V_NEEDLE+1
	LDA	T_LEN
	STA	V_NEEDLEN
	LDA	V_LISTLEN
	STA	V_REM
	LDA	V_LISTLEN+1
	STA	V_REM+1
	LDA	#<listbuf
	STA	V_SCAN
	LDA	#>listbuf
	STA	V_SCAN+1
find_outer:
	; remaining >= needlen?
	LDA	V_REM+1
	BNE	find_cmp
	LDA	V_REM
	CMP	V_NEEDLEN
	BCC	find_notfound
find_cmp:
	LDY	#0
find_cmp_loop:
	LDA	(V_SCAN),Y
	CMP	(V_NEEDLE),Y
	BNE	find_next
	INY
	CPY	V_NEEDLEN
	BNE	find_cmp_loop
	RTS
find_next:
	INC	V_SCAN
	BNE	find_noc1
	INC	V_SCAN+1
find_noc1:
	LDA	V_REM
	BNE	find_noc2
	DEC	V_REM+1
find_noc2:
	DEC	V_REM
	JMP	find_outer
find_notfound:
	LDA	#0
	STA	T_EXP
	LDA	#1
	JMP	t_fail

* ---------------- data ----------------
wild	DTA	C'D1:*.*',$9B
dira	DTA	C'D1:DIRA',$9B
subpath	DTA	C'D1:>DIRA>SUB>IGNORED',$9B
newdir	DTA	C'D1:NEWDIR',$9B
new8	DTA	C'D1:NEW8',$9B
cwd_sub	DTA	C'D1:DIRA>SUB',$9B
cwd_root DTA	C'D1:>',$9B
parent_file DTA C'D1:<A.DAT',$9B

short_startup DTA C'  STARTUP BAT 001',$9B
short_alpha DTA C'  ALPHA   DAT 001',$9B
short_prot DTA C'* PROT    DAT 001',$9B
.if SECTOR_SIZE = 128
short_beta DTA C'  BETA    TXT 003',$9B
.else
short_beta DTA C'  BETA    TXT 002',$9B
.endif
short_dira DTA C'  DIRA    '
	DTA	$C4,$C9,$D2
	DTA	C' 001',$9B
short_big DTA C'  BIG     DAT 256',$9B
short_free DTA C' FREE SECTORS',$9B

long_volume DTA C'Volume:    LISTVOL ',$9B
long_dir DTA C'Directory: MAIN    ',$9B
long_beta DTA C'BETA     TXT    300 28-11-95 22:14 ',$9B
long_dir_marker DTA C'<DIR>  28-11-95 22:14 ',$9B
long_free DTA C' FREE SECTORS',$9B

buf	.ds	32
listbuf	.ds	512

	RUN	start
