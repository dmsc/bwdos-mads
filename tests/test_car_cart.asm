*************************************
* Minimal 8K cartridge for CAR test *
*************************************

	OPT	h-	; raw binary, no XEX headers
	OPT	f+	; zero-fill gaps

	ORG	$A000

CART_SIG DTA	$C5	; checkable ROM signature at $A000

START	LDA	#$5A
	STA	$A2		; marker checked by TEST.COM
	RTS

INIT	RTS

	ORG	$BFFA
	.WORD	START	; cartridge start vector
	.BYTE	0	; OS cartridge signature
	.BYTE	5	; flags: disk boot + CAR boot
	.WORD	INIT	; cartridge init vector
