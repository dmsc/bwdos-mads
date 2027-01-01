*************************************
* Disk change/swap tests (RCl $94)  *
*************************************
* All swaps happen with no files open on the affected drives, as required
* by the BW-DOS documentation.  Tests verify that DOS detects the change on
* the next OPEN and uses the new disk parameters.

	ICL	"common/testlib.inc"

T_SLOT1	EQU	$9B
T_SLOT2	EQU	$9C
T_UNIT	EQU	$9D

start:
	JSR	t_begin

* --- Step 1: initial disk state checks ---
	SETSTEP 1
	LDA	#<d1orig
	STA	T_NAME
	LDA	#>d1orig
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#8
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok
	LDA	#<origdata
	STA	T_PTR1
	LDA	#>origdata
	STA	T_PTR1+1
	LDA	#<buf
	STA	T_PTR2
	LDA	#>buf
	STA	T_PTR2+1
	LDA	#8
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_check_mem
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	CHECKPOINT

* --- Step 2: swap D1 with D8 (different volume), verify contents/writes ---
	SETSTEP 2
	LDA	#1
	LDX	#8
	JSR	t_swap_slots
	SETEXP 1
	JSR	t_check_err

	; NEW8.DAT only exists on the alternate disk now in D1
	LDA	#<d1new8
	STA	T_NAME
	LDA	#>d1new8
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
	LDA	#<alt8
	STA	T_PTR1
	LDA	#>alt8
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

	; ORIG.DAT must no longer exist in D1
	LDA	#<d1orig
	STA	T_NAME
	LDA	#>d1orig
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	SETEXP FNTFND
	JSR	t_check_err

	; write new file to the swapped-in disk
	LDA	#<d1w8
	STA	T_NAME
	LDA	#>d1w8
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<w8data
	STA	T_BUF
	LDA	#>w8data
	STA	T_BUF+1
	LDA	#9
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_write
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	; the old D1 disk is now in slot D8
	LDA	#<d8orig
	STA	T_NAME
	LDA	#>d8orig
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#8
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok
	LDA	#<origdata
	STA	T_PTR1
	LDA	#>origdata
	STA	T_PTR1+1
	LDA	#<buf
	STA	T_PTR2
	LDA	#>buf
	STA	T_PTR2+1
	LDA	#8
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_check_mem
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	; swap back: D1 has original disk again
	LDA	#1
	LDX	#8
	JSR	t_swap_slots
	SETEXP 1
	JSR	t_check_err

	LDA	#<d1orig
	STA	T_NAME
	LDA	#>d1orig
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	LDA	#<d1new8
	STA	T_NAME
	LDA	#>d1new8
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	SETEXP FNTFND
	JSR	t_check_err

	LDA	#<d1w8
	STA	T_NAME
	LDA	#>d1w8
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	SETEXP FNTFND
	JSR	t_check_err

	; the written file must be on the alternate image (now D8)
	LDA	#<d8w8
	STA	T_NAME
	LDA	#>d8w8
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#9
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok
	LDA	#<w8data
	STA	T_PTR1
	LDA	#>w8data
	STA	T_PTR1+1
	LDA	#<buf
	STA	T_PTR2
	LDA	#>buf
	STA	T_PTR2+1
	LDA	#9
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_check_mem
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	CHECKPOINT

* --- Step 3: swap D1 with D4 (same volume, different seq/random) ---
	SETSTEP 3
	LDA	#1
	LDX	#4
	JSR	t_swap_slots
	SETEXP 1
	JSR	t_check_err

	; SAMEVOL.DAT exists only on D4
	LDA	#<d1same
	STA	T_NAME
	LDA	#>d1same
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
	LDA	#<from11
	STA	T_PTR1
	LDA	#>from11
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

	LDA	#<d1orig
	STA	T_NAME
	LDA	#>d1orig
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	SETEXP FNTFND
	JSR	t_check_err

	; write to D4 disk while mounted as D1
	LDA	#<d1w4
	STA	T_NAME
	LDA	#>d1w4
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<w4data
	STA	T_BUF
	LDA	#>w4data
	STA	T_BUF+1
	LDA	#9
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_write
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	LDA	#1
	LDX	#4
	JSR	t_swap_slots
	SETEXP 1
	JSR	t_check_err

	LDA	#<d1orig
	STA	T_NAME
	LDA	#>d1orig
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	LDA	#<d4same
	STA	T_NAME
	LDA	#>d4same
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	LDA	#<d4w4
	STA	T_NAME
	LDA	#>d4w4
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#9
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok
	LDA	#<w4data
	STA	T_PTR1
	LDA	#>w4data
	STA	T_PTR1+1
	LDA	#<buf
	STA	T_PTR2
	LDA	#>buf
	STA	T_PTR2+1
	LDA	#9
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_check_mem
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok
	CHECKPOINT

* --- Step 4: swap D1 with D10 (128-byte -> 256-byte geometry) ---
	SETSTEP 4
	LDA	#1
	JSR	t_sio_status
	SETEXP 1
	JSR	t_check_err
	LDA	$2EA
	SETEXP $10
	JSR	t_check_a

	LDA	#1
	LDX	#10
	JSR	t_swap_slots
	SETEXP 1
	JSR	t_check_err

	LDA	#1
	JSR	t_sio_status
	SETEXP 1
	JSR	t_check_err
	LDA	$2EA
	SETEXP $30
	JSR	t_check_a

	; read GEO.DAT: 300-byte pattern spanning two 256-byte sectors
	LDA	#<d1geo
	STA	T_NAME
	LDA	#>d1geo
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDX	#$10
	JSR	t_getlen
	JSR	t_check_ok
	LDA	T_POS
	SETEXP <300
	JSR	t_check_a
	LDA	T_POS+1
	SETEXP >300
	JSR	t_check_a
	LDA	T_POS+2
	SETEXP 0
	JSR	t_check_a

	; first 128 bytes at offset 0
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#128
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDA	#91
	STA	T_SEED
	LDA	#128
	JSR	t_cmp_buf_pattern

	; next 128 bytes at offset 128
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#128
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok
	LDA	#128
	JSR	t_cmp_buf_pattern

	; last 44 bytes at offset 256 (second 256-byte data sector)
	LDA	#0
	STA	T_POS
	LDA	#1
	STA	T_POS+1
	LDA	#0
	STA	T_POS+2
	LDX	#$10
	JSR	t_point
	JSR	t_check_ok
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#44
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_read
	JSR	t_check_ok
	LDA	#44
	JSR	t_cmp_buf_pattern
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	; write new 300-byte file on 256-byte geometry disk
	LDA	#<d1gwrite
	STA	T_NAME
	LDA	#>d1gwrite
	STA	T_NAME+1
	LDA	#8
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDA	#<buf
	STA	T_BUF
	LDA	#>buf
	STA	T_BUF+1
	LDA	#0
	STA	T_POS
	STA	T_POS+1
	STA	T_POS+2
	LDA	#92
	STA	T_SEED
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
	LDA	#44
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	JSR	t_fill_pattern
	LDA	#44
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDX	#$10
	JSR	t_write
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	LDA	#1
	LDX	#10
	JSR	t_swap_slots
	SETEXP 1
	JSR	t_check_err

	LDA	#1
	JSR	t_sio_status
	SETEXP 1
	JSR	t_check_err
	LDA	$2EA
	SETEXP $10
	JSR	t_check_a

	LDA	#<d1orig
	STA	T_NAME
	LDA	#>d1orig
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	LDA	#<d1geo
	STA	T_NAME
	LDA	#>d1geo
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	SETEXP FNTFND
	JSR	t_check_err

	; the old D1 disk is now in the 256-byte D10 slot
	LDA	#10
	JSR	t_sio_status
	SETEXP 1
	JSR	t_check_err
	LDA	$2EA
	SETEXP $30
	JSR	t_check_a
	CHECKPOINT

* --- Step 5: swap with empty slot D13, then swap back ---
	SETSTEP 5
	LDA	#1
	LDX	#13
	JSR	t_swap_slots
	SETEXP 1
	JSR	t_check_err

	; D1 now has no disk: SIO timeout
	LDA	#1
	JSR	t_sio_status
	SETEXP $8A
	JSR	t_check_err

	LDA	#1
	LDX	#13
	JSR	t_swap_slots
	SETEXP 1
	JSR	t_check_err

	LDA	#1
	JSR	t_sio_status
	SETEXP 1
	JSR	t_check_err
	LDA	$2EA
	SETEXP $10
	JSR	t_check_a

	LDA	#<d1orig
	STA	T_NAME
	LDA	#>d1orig
	STA	T_NAME+1
	LDA	#4
	LDX	#$10
	JSR	t_open
	JSR	t_check_ok
	LDX	#$10
	JSR	t_close
	JSR	t_check_ok

	; invalid swap (same slot) returns NAK
	LDA	#1
	LDX	#1
	JSR	t_swap_slots
	SETEXP $8B
	JSR	t_check_err
	CHECKPOINT

	JMP	t_pass

; Compare A bytes at buf with pattern at T_POS/T_SEED; advances T_POS
t_cmp_buf_pattern:
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDA	T_LEN
	STA	T_CHUNK
	LDA	#<expbuf
	STA	T_BUF
	LDA	#>expbuf
	STA	T_BUF+1
	JSR	t_fill_pattern
	LDA	T_CHUNK
	STA	T_LEN
	LDA	#0
	STA	T_LEN+1
	LDA	#<expbuf
	STA	T_PTR1
	LDA	#>expbuf
	STA	T_PTR1+1
	LDA	#<buf
	STA	T_PTR2
	LDA	#>buf
	STA	T_PTR2+1
	JMP	t_check_mem

; Swap slots A and X using RespeQt RCl $46/$94; returns Y status
t_swap_slots:
	STA	T_SLOT1
	STX	T_SLOT2
	LDA	T_SLOT1
	CMP	#10
	BCC	sw_enc1
	CLC
	ADC	#16
sw_enc1:
	STA	T_MODE
	LDA	T_SLOT2
	CMP	#10
	BCC	sw_enc2
	CLC
	ADC	#16
sw_enc2:
	STA	T_TMP2
	LDA	#$46
	STA	$300
	LDA	#1
	STA	$301
	LDA	#$94
	STA	$302
	LDA	#0
	STA	$303
	STA	$304
	STA	$305
	LDA	#6
	STA	$306
	LDA	#0
	STA	$308
	STA	$309
	LDA	T_MODE
	STA	$30A
	LDA	T_TMP2
	STA	$30B
	JSR	$E459
	RTS

; SIO status request for unit A; returns Y status, fills $2EA..$2ED
t_sio_status:
	STA	T_UNIT
	LDA	#$31
	STA	$300
	LDA	T_UNIT
	STA	$301
	LDA	#$53
	STA	$302
	LDA	#$40
	STA	$303
	LDA	#$EA
	STA	$304
	LDA	#$02
	STA	$305
	LDA	#$0F
	STA	$306
	LDA	#$04
	STA	$308
	LDA	#$00
	STA	$309
	LDA	#$00
	STA	$30A
	STA	$30B
	JSR	$E459
	RTS

d1orig	DTA	C'D1:ORIG.DAT',$9B
d1new8	DTA	C'D1:NEW8.DAT',$9B
d1w8	DTA	C'D1:W8.DAT',$9B
d8orig	DTA	C'D8:ORIG.DAT',$9B
d8w8	DTA	C'D8:W8.DAT',$9B
d1same	DTA	C'D1:SAMEVOL.DAT',$9B
d1w4	DTA	C'D1:W4.DAT',$9B
d4same	DTA	C'D4:SAMEVOL.DAT',$9B
d4w4	DTA	C'D4:W4.DAT',$9B
d1geo	DTA	C'D1:GEO.DAT',$9B
d1gwrite DTA	C'D1:GWRITE.DAT',$9B
origdata DTA	C'ORIGINAL'
alt8	DTA	C'ALT8'
w8data	DTA	C'WRITTEN10'
from11	DTA	C'FROM11'
w4data	DTA	C'WRITTEN11'
buf	.ds	128
expbuf	.ds	128

	RUN	start
