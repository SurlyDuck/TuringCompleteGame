include OS

; Available syscall
const HALT    = 0x00
const GETC    = 0x01
const PUTC    = 0x03
const PUTS    = 0x04
const DISPLAY = 0x05
const SLEEPM  = 0x06

;Syscall parameters
const nr     = r1
const return = r1
const arg0   = r2
const arg1   = r3
const arg2   = r4
const arg3   = r5
const arg4   = r6
const arg5   = r7

; Devices parameters
const DISPLAY_MODE         = 0x00
const DISPLAY_OFFSET       = 0x01
const DISPLAY_FOREGROUND   = 0x02
const DISPLAY_BACKGROUND   = 0x03
const DISPLAY_FONT         = 0x02
const DISPLAY_ASCII_8      = 0x00
const DISPLAY_ASCII_32     = 0x01
const DISPLAY_PIXEL_8      = 0x02
const DISPLAY_PIXEL_32     = 0x03
const DISPLAY_RESOLUTION   = 0x02

; System call table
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

const GAME_COLOR     = 0x34
const PAD_WIDTH      = 2
const PAD_HEIGHT     = 10
const BALL_RADIUS    = 2 
const screen_width   = 68
const screen_height  = 51
const ball_posx      = r7 ; Q8.8
const ball_posy      = r8 ; Q8.8
const pad1_posx      = r9
const pad1_posy      = r10
const current_buffer = r11
const pad0_posx      = r12
const pad0_posy      = r13

orig:
	mov current_buffer, back_buffer
	call config_screen
	call init_game
	call game_loop
	
	; The game is over
	mov nr, HALT
	syscall
	
game_loop:
	; Logic
	call get_player_input
	call move_player_0
	call move_player_1
	call move_ball
	call handle_collisions
	
	; Drawing
	call clear_buffer
	call draw_pad0
	call draw_pad1
	call draw_ball
	call swap_buffer
	
	
	next_frame:
	mov nr, SLEEPM
	mov arg0, 16
	syscall 
	
	jmp game_loop
	
	ret

handle_collisions:
	push r1
	push r2
	push r3
	
	; Collided with the right border ? 
	mov r1, ball_posx
	lsr r1, r1, 8
	add r1, r1, BALL_RADIUS
	cmp r1, screen_width
	sub r1, r1, BALL_RADIUS
	jge handle_collisions_with_border
	
	; Collided with the left border ?
	cmp r1, 0
	jle handle_collisions_with_border
	
	; Collided with right pad ?
	handle_collisions_check_0:
	mov r2, screen_width
	sub r2, r2, PAD_WIDTH
	sub r2, r2, 1 ; ??? I don't think I should be doing this, but it works
	add r1, r1, BALL_RADIUS
	cmp r1, r2
	jbe handle_collisions_end
	
	jmp handle_collisions_with_border
	
	handle_collisions_check_1:
	
	handle_collisions_with_border:
		mov r2, ball_dx
		load_16 r1, [r2]
		neg r1, r1
		store_16 [r2], r1
		
		mov r2, ball_speed
		load_16 r1, [r2]
		add r1, r1, 0x40
		store_16 [r2], r1
		jmp handle_collisions_end
	handle_collisions_with_pads:
	
	handle_collisions_end:
	pop r3
	pop r2
	pop r1
	ret

move_ball:
	push r1
	push r2
	push r3
	push r4
	push r5
	mov r1, ball_dx
	load_16 r1, [r1]
	mov r2, ball_dy
	load_16 r2, [r2]
	mov r3, ball_speed
	load_16 r3, [r3]
	mov r4, zr
	
	; signed extended ball_dx/dy and ball_speed before multiplying and scaling it
	sign_extend_dx:
	lsr r4, r1, 15
	cmp r4, 0 
	je sign_extend_speed
	mov r4, extended_or_value
	load_32 r4, [r4]
	or r1, r1, r4
	
	sign_extend_speed:
	mov r4, zr
	lsr r4, r3, 15
	cmp r4, 0 
	je sign_extended_dy
	mov r4, extended_or_value
	load_32 r4, [r4]
	or r3, r3, r4
	
	sign_extended_dy:
	; TODO
	
	mul r4, r1, r3
	asr r4, r4, 8
	add ball_posx, ball_posx, r4
	mov r4, zr
	; TODO: dy
	;mul r4, r2, r3
	;add ball_posy, ball_posy, r4
	
	move_ball_end:
	pop r5
	pop r4
	pop r3
	pop r2
	pop r1
	ret

draw_ball:
	push r1
	push r2
	push r3
	push r4
	push r5
	push r6
	
	lsr r1, ball_posx, 8
	lsr r2, ball_posy, 8
	mov r3, BALL_RADIUS
	
	mul r5, r2, screen_width
	add r5, r1, r5
	add r5, current_buffer, r5
	
	mov r6, GAME_COLOR
	
	draw_ball_loop_y:
		cmp r3, 0x00
		je draw_ball_end
		mov r4, BALL_RADIUS
		draw_ball_loop_x:
			store_8 [r5], r6
			add r5, r5, 0x01
			sub r4, r4, 0x01
			cmp r4, 0x00
			jne draw_ball_loop_x
			
			sub r3, r3, 0x01
			add r5, r5, screen_width
			sub r5, r5, BALL_RADIUS
			jmp draw_ball_loop_y
			
	draw_ball_end:
	pop r6
	pop r5
	pop r4
	pop r3
	pop r2
	pop r1
	ret

get_player_input:
	push r2
	push r3
	
	mov r2, last_input
	mov nr, GETC
	mov arg0, r2
	mov arg1, 0x0
	syscall
	
	load_8 r3, [r2]
	cmp r3, 0x73
	jb add_player_1_input
	cmp r3, 0x00
	je end_player_input
	
	add_player_0_input:
	mov r2, last_input_player_0
	store_8 [r2], r3
	jmp end_player_input
	add_player_1_input:
	mov r2, last_input_player_1
	store_8 [r2], r3
	
	end_player_input:
	pop r3
	pop r2
	ret

move_player_0:
	mov r3, last_input_player_0
	load_8 r3, [r3]
	cmp r3, 0x73 ; `s`
	je move_player_0_down
	cmp r3, 0x77 ; `w`
	je move_player_0_up
	ret
	
	move_player_0_down:
		mov r3, screen_height
		sub r3, r3, PAD_HEIGHT
		cmp r3, pad0_posy
		je move_player_0_down_end
		
		add pad0_posy, pad0_posy, 1
		
		move_player_0_down_end:
		ret
	move_player_0_up:
		cmp pad0_posy, 0x00
		je move_player_0_up_end
		
		sub pad0_posy, pad0_posy, 1
		
		move_player_0_up_end:
		ret

move_player_1:
	mov r3, last_input_player_1
	load_8 r3, [r3]
	cmp r3, 0x03 ; `down arrow key`
	je move_player_1_down
	cmp r3, 0x01 ; `up arrow key`
	je move_player_1_up
	ret
	
	move_player_1_down:
		mov r3, screen_height
		sub r3, r3, PAD_HEIGHT
		cmp r3, pad1_posy
		je move_player_1_down_end
		
		add pad1_posy, pad1_posy, 1
		
		move_player_1_down_end:
		ret
	move_player_1_up:
		cmp pad1_posy, 0x00
		je move_player_0_up_end
		
		sub pad1_posy, pad1_posy, 1
		
		move_player_1_up_end:
		ret

draw_pad0:
	push r1
	push r2
	push r3
	push r4
	push r5
	
	mov r1, PAD_WIDTH
	mov r2, PAD_HEIGHT
	mov r3, current_buffer ; Screen pointer
		
	mov r4, pad0_posy
	mul r4, r4, screen_width
	add r4, r4, pad0_posx
	add r3, r4, r3
	
	mov r5, GAME_COLOR ; Pad color
	draw_pad0_loop_y:
		cmp r2, 0
		je draw_pad0_end
	
		draw_pad0_loop_x:
			store_8 [r3], r5
			add r3, r3, 1
			sub r1, r1, 1
			cmp r1, 0
			jne draw_pad0_loop_x
			
			sub r2, r2, 1
			sub r3, r3, PAD_WIDTH
			add r3, r3, screen_width
			mov r1, PAD_WIDTH
			jmp draw_pad0_loop_y
	draw_pad0_end:
		pop r5
		pop r4
		pop r3
		pop r2
		pop r1
		ret
		
draw_pad1:
	push r1
	push r2
	push r3
	push r4
	push r5
	
	mov r1, PAD_WIDTH
	mov r2, PAD_HEIGHT
	mov r3, current_buffer ; Screen pointer
		
	mov r4, pad1_posy
	mul r4, r4, screen_width
	add r4, r4, pad1_posx
	add r3, r4, r3
	
	mov r5, GAME_COLOR ; Pad color
	draw_pad1_loop_y:
		cmp r2, 0
		je draw_pad1_end
	
		draw_pad1_loop_x:
			store_8 [r3], r5
			add r3, r3, 1
			sub r1, r1, 1
			cmp r1, 0
			jne draw_pad1_loop_x
			
			sub r2, r2, 1
			sub r3, r3, PAD_WIDTH
			add r3, r3, screen_width
			mov r1, PAD_WIDTH
			jmp draw_pad1_loop_y
	draw_pad1_end:
		pop r5
		pop r4
		pop r3
		pop r2
		pop r1
		ret

init_game:
	push r1
	push r2
	push r3
	mov r1, screen_height
	div r1, r1, 2
	mov r2, PAD_HEIGHT
	div r2, r2, 2
	mov r3, BALL_RADIUS
	div r3, r3, 2
	
	mov pad1_posx, screen_width
	sub pad1_posx, pad1_posx, PAD_WIDTH 
	mov pad1_posy, r1
	sub pad1_posy, pad1_posy, r2
	
	mov pad0_posx, 0
	mov pad0_posy, r1
	sub pad0_posy, pad0_posy, r2
	
	mov ball_posx, screen_width
	div ball_posx, ball_posx, 2
	sub ball_posx, ball_posx, r3
	lsl ball_posx, ball_posx, 8
	mov ball_posy, r1
	sub ball_posy, ball_posy, r3
	lsl ball_posy, ball_posy, 8
	
	pop r3
	pop r2
	pop r1

swap_buffer:
	push nr
	push arg0
	push arg1
	push r13
	push r12
	
	mov nr, DISPLAY
	mov arg0, DISPLAY_OFFSET
	mov arg1, current_buffer
	syscall
	
	mov r13, front_buffer
	mov r12, back_buffer
	
	cmp r13, current_buffer
	je swap_1
	cmp r12, current_buffer
	je swap_2
	
	swap_1: 
		mov current_buffer, back_buffer
		jmp swap_end
	swap_2:
		mov current_buffer, front_buffer
		jmp swap_end
	swap_end:
		pop r12
		pop r13
		pop arg1
		pop arg0
		pop nr
		ret
	
; I need to improve this subroutine
; The machine can clear 32 bits instead of 8 at a time
; but doing so may overshoot the memory buffer
clear_buffer:
	push r1
	push r2
	push r3
	
	and r1, r1, 0x00
	add r1, r1, screen_width
	mul r1, r1, screen_height
	
	mov r2, current_buffer
	add r2, r2, r1
	sub r2, r2, 1
	mov r3, current_buffer

	clear_buffer_loop:
		store_8 [r2], zr
		sub r2, r2, 1
		cmp r2, r3
		jne clear_buffer_loop
		store_8 [r2], zr
	
	pop r3
	pop r2
	pop r1
	ret

config_screen:
	mov nr, DISPLAY
	mov arg0, DISPLAY_MODE
	mov arg1, DISPLAY_PIXEL_8
	syscall
	
	mov nr, DISPLAY
	mov arg0, DISPLAY_RESOLUTION
	mov arg1, 16 ;68 x 51
	syscall
	
	mov nr, DISPLAY
	mov arg0, DISPLAY_OFFSET
	mov arg1, front_buffer
	syscall
	
	ret

; Q8.8
ball_dx: U16 0x100 ;0xFF00
ball_dy: U16 0x00
ball_speed: U16 0x80

; Using this value to sign extended a signed negative number
extended_or_value: U32 0xFFFF0000

last_input: U8 0x00
last_input_player_0: U8 0x00
last_input_player_1: U8 0x00

front_buffer:
U27744 0x0

back_buffer:
U27744 0x0

