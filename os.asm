; NR--RETURN--ARG0--ARG1--ARG2--ARG3--ARG4--ARG5
; R1--R1------R2----R3----R4----R5----R6----R7

; NR----NAME---------ARG0--ARG1---ARG2--ARG3--ARG4--ARG5
; 0x00--HALT---------****--****---****--****--****--****
; 0x01--GETC---------BUFR--BLCK---****--****--****--****
; 0x02--GETS---------BUFR--BYTES--TERM--****--****--****
; 0x03--PUTC---------SCRP--CHAR---****--****--****--****
; 0x04--PUTS---------STRP--TERM---SCRP--BASE--****--****
; 0x05--DISPLAY------SETT--VALUE--****--****--****--****
; 0x06--SLEEPM-------TIME--****---****--****--****--****

const HALT    = 0x00
const GETC    = 0x01
const PUTC    = 0x03
const PUTS    = 0x04
const DISPLAY = 0x05
const SLEEPM  = 0x06

const nr     = r1
const return = r1
const arg0   = r2
const arg1   = r3
const arg2   = r4
const arg3   = r5
const arg4   = r6
const arg5   = r7


; --------------- VECTORS ---------------
; 0x00000000 - user space
pub _VECTOR_RESET: jmp __OS_START

; 0x00000004
pub __syscall:
	push r2
	push r3
	push r4
	push r5
	push r6
	push r7
	push r8
	push r9
	push r10
	push r11
	push r12
	push r13
	
	; --------------- SYSCALL CALLING ROUTINES ---------------
	cmp nr, SLEEPM
	je sys_sleepm
	cmp nr, DISPLAY
	je sys_display
	cmp nr, GETC
	je sys_getc
	cmp nr, PUTS
	je sys_puts
	cmp nr, PUTC
	je sys_putc
	
	jmp sys_invalid
	
	sys_sleepm:
		call __SYSCALL_sleepm
		jmp end
	sys_display:
		call __SYSCALL_display
		jmp end
	sys_getc:
		call __SYSCALL_getc
		jmp end
	sys_puts:
		call __SYSCALL_puts
		jmp end
	sys_putc:
		call __SYSCALL_putc
		jmp end
	sys_invalid:
		call __SYSCALL_halt
		jmp end
	
	end:
	pop r13
	pop r12
	pop r11
	pop r10
	pop r9
	pop r8
	pop r7
	pop r6
	pop r5
	pop r4
	pop r3
	pop r2
	
	ret

__SYSCALL_getc:
	; NR----NAME---------ARG0--ARG1---ARG2--ARG3--ARG4--ARG5
	; 0x01--GETC---------BUFR--BLCK---****--****--****--****
	; Get one character from the keyboard device and store it at BUFR.
	; Ignores `up event` key
	; BUFR   - Address in memory to store the character
	; BLCK   - 0x00 for blocking polling, 0x01 for one reading
	; Return - 0x00 for success, 0x01 for when theres nothing to read
	cmp arg1, 0x1
	jae __SYSCAL_GETC_BLOCK_LOOP
	
	__SYSCAL_GETC_NONBLOCK_LOOP:
		keyboard r13
		cmp r13, 0x00
		je __SYSCALL_GETC_RET_FAILURE
		
		; Ignoring up event keys
		lsr r12, r13, 8
		cmp r12, 0
		je __SYSCAL_GETC_NONBLOCK_LOOP
		
		store_8 [arg0], r13
		cmp r13, 0
		je __SYSCALL_GETC_RET_FAILURE
		jmp __SYSCALL__GETC_RET_SUCESS
		
	__SYSCAL_GETC_BLOCK_LOOP:
		keyboard r13
		cmp r13, 0x00
		je __SYSCAL_GETC_BLOCK_LOOP
		
		; Ignoring up event keys
		lsr r12, r13, 8
		cmp r12, 0
		je __SYSCAL_GETC_BLOCK_LOOP
		
		store_8 [arg0], r13
		cmp r13, 0
		je __SYSCALL_GETC_RET_FAILURE
		jmp __SYSCALL__GETC_RET_SUCESS
		
		
	__SYSCALL__GETC_RET_SUCESS:
		mov return, 0x00
		ret
		
	__SYSCALL_GETC_RET_FAILURE:
		mov return, 0x01
		ret
	

__SYSCALL_gets:

__SYSCALL_putc:
	; 0x03--PUTC---------STRP--CHAR---****--****--****--****
	; Copy one character to STRP
	; SCRP   - Screen pointer, char destination
	; CHAR   - character to be copied to SCRP
	; Return - 0x00 on success, 0x01 on error
	store_8 [arg0], arg1
	mov return, 0x00
	ret

__SYSCALL_puts:
	; 0x04--PUTS---------STRP--TERM---SCRP--BASE--****--****
	; Copy a string of characters pointed by STRP to SCRP.
	; Supports some escape codes, but expects a 96x40 character screen
	; STRP   - String pointer
	; TERM   - Character indicating end of string
	; SCRP   - Screen pointer, destination of the string
	; BASE   - Optional screen pointer base. For handling escape codes
	; Return - Amount of characters written to SCRP
	and r12, r12, 0x00 ; Characters written count
	__SYSCALL_puts_loop:
		load_8 r13, [arg0]
		cmp r13, arg1
		je __SYSCALL_puts_end
		
		cmp r13, 0x0A
		je __SYSCALL_puts_linefeed
		
		add r12, r12, 0x1
		
		store_8 [arg2], r13
		;cmp r12, arg1          ;This syscall used to accept predefined size strings
		;jae __SYSCALL_puts_end
		
		add arg2, arg2, 0x01
		add arg0, arg0, 0x01
		jmp __SYSCALL_puts_loop
	
	; ---- ESCAPE CODES ----
	__SYSCALL_puts_linefeed:
		mov r10, arg2
		sub r10, r10, arg3
		mod r10, r10, 96
		mov r9, 96
		sub r9, r9, r10
		add arg2, arg2, r9
		add r12, r12, r9
	
		add arg0, arg0, 0x01
		jmp __SYSCALL_puts_loop
		
	
	__SYSCALL_puts_end:
		mov return, r12
		ret
		
__SYSCALL_display:
	; NR----NAME---------ARG0--ARG1---ARG2--ARG3--ARG4--ARG5
	; 0x05--DISPLAY------SETT--VALUE--****--****--****--****
	; Change value of screen setting
	; SETT   - Screen setting to be changed
	; VALUE  - New value for the screen setting
	; Return - 0x00 for success, 0x01 for failure
	screen arg0, arg1
	mov return, 0x00
	ret

__SYSCALL_sleepm:
	; NR--RETURN--ARG0--ARG1--ARG2--ARG3--ARG4--ARG5
	; 0x06--SLEEPM-------TIME--****---****--****--****--****
	; Sleep for ARG1 milliseconds
	; TIME   - Time in milliseconds to sleep
	; RETURN - Actual time spent sleeping in nano seconds
	time_0 r13
	__SYSCALL_sleepm_loop:
		time_0 r12
		sub r12, r12, r13
		div r12, r12, 1000
		div r12, r12, 1000
		cmp r12, arg0
		jb __SYSCALL_sleepm_loop
	time_0 r12
	sub r12, r13, r12
	mov return, r12
	ret
	
__SYSCALL_halt:
	; NR----NAME---------ARG0--ARG1---ARG2--ARG3--ARG4--ARG5
	; 0x00--HALT---------****--****---****--****--****--****
	; Just halts execution.
	nop
	nop
	jmp __SYSCALL_halt

; User code starts here
__OS_START:

