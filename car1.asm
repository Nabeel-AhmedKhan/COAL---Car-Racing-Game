org 0x100     ; We are creating a .com file, which always starts at offset 0x100

section .text

_start:
    call set_graphics_mode   ; Switch to 320x200 256-color mode

game_loop:
    call wait_for_vsync      ; Wait for vertical retrace to prevent flickering
    call draw_background     ; Draw the 'track'
    call draw_car            ; Draw the 'car' on top
    call read_input          ; Check keyboard for movement or quit

    ; (Game logic would go here - e.g., move opponents, check collisions)
    
    jmp game_loop            ; Repeat forever (until 'q' is pressed)

;-------------------------------------------------
; SUBROUTINES
;-------------------------------------------------

; Sets video mode to 320x200 256-color (Mode 13h)
set_graphics_mode:
    mov ax, 0x0013   ; AH=0 (Set Mode), AL=13h (320x200 256-color)
    int 0x10         ; Call BIOS video interrupt
    ret

; Sets video mode back to 80x25 text (Mode 3h)
exit_graphics_mode:
    mov ax, 0x0003   ; AH=0 (Set Mode), AL=3h (80x25 16-color text)
    int 0x10         ; Call BIOS video interrupt
    ret

; Exits the program and returns to DOS
exit_program:
    call exit_graphics_mode  ; Clean up by returning to text mode
    mov ax, 0x4C00           ; AH=4Ch (Terminate with Error Code), AL=0 (No error)
    int 0x21                 ; Call DOS interrupt
    ret

; Waits for the monitor's vertical retrace to begin
; This prevents screen tearing/flickering
wait_for_vsync:
    mov dx, 0x03DA   ; VGA Status Port
.wait_start:
    in al, dx        ; Read status
    test al, 0x08    ; Check 'vertical retrace' bit
    jz .wait_start   ; Loop until bit is set (retrace started)
.wait_end:
    in al, dx
    test al, 0x08
    jnz .wait_end    ; Loop until bit is clear (retrace ended)
    ret

; Fills the entire screen with a single color
draw_background:
    pusha            ; Save all general-purpose registers
    mov ax, 0xA000   ; Video memory segment
    mov es, ax       ; Set Extra Segment (ES) to video memory
    xor di, di       ; Set Destination Index (DI) to 0 (start of video mem)
    mov al, 8        ; Color to draw (8 = dark gray)
    mov ah, al       ; Duplicate color into AH
    mov cx, (320*200)/2 ; Number of pixels / 2 (we write one WORD at a time)
    rep stosw        ; Repeat Store Word: [ES:DI] = AX, then DI = DI + 2
    popa             ; Restore all registers
    ret

; Draws the car (a simple rectangle) at its current [car_x, car_y]
draw_car:
    pusha
    mov ax, 0xA000
    mov es, ax          ; ES points to video memory
    
    mov cx, [car_height] ; Outer loop count (height)
    mov dx, [car_y]      ; Current Y position (for outer loop)

.y_loop:
    push cx              ; Save outer loop count
    mov cx, [car_width]  ; Inner loop count (width)
    mov bx, [car_x]      ; Current X position (for inner loop)

.x_loop:
    ; Calculate memory offset: (Y * 320) + X
    mov ax, dx           ; AX = Y
    mov di, 320          ; 320 pixels per line
    mul di               ; DX:AX = Y * 320 (we only care about AX)
    add ax, bx           ; AX = (Y * 320) + X
    mov di, ax           ; DI = final memory offset
    
    mov al, 12           ; Color (12 = bright red)
    mov [es:di], al      ; Draw the pixel at ES:DI
    
    inc bx               ; Move to next X
    loop .x_loop         ; Repeat for width
    
    pop cx               ; Restore outer loop count
    inc dx               ; Move to next Y
    loop .y_loop         ; Repeat for height

    popa
    ret

; Reads keyboard input and updates game state
read_input:
    mov ah, 0x01     ; BIOS Check Keyboard Buffer
    int 0x16
    jz .no_key       ; Zero Flag is set if no key is waiting

    ; A key is waiting, so let's get it
    mov ah, 0x00     ; BIOS Get Keystroke
    int 0x16

    ; Check for 'q' to quit
    cmp al, 'q'
    je exit_program

    ; Check for scancodes
    cmp ah, 0x4B     ; Scan code for Left Arrow
    je .move_left
    
    cmp ah, 0x4D     ; Scan code for Right Arrow
    je .move_right
    
    jmp .no_key      ; Ignore any other key

.move_left:
    dec word [car_x] ; Move car left (decrement X)
    jmp .no_key

.move_right:
    inc word [car_x] ; Move car right (increment X)
    ; (We would add bounds checking here to stop at screen edge)

.no_key:
    ret

section .data
    car_x    dw  155   ; Initial X position (center-ish)
    car_y    dw  170   ; Initial Y position (bottom)
    car_width  dw 10
    car_height dw 16