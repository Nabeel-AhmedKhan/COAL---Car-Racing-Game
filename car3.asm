[org 0x100]
jmp start

; --- Variables ---
; Player is fixed at Row 18 (Bottom area)
player_pos      dw (18 * 80 + 35) * 2 

; Timers (Count down)
; FIX: Initialize timer_obstacle to 20 (not 0) so it starts spawning immediately
timer_obstacle  dw 20 
timer_coin      dw 50
timer_fuel      dw 100

; Pattern for road lines (0-3)
road_pattern    dw 0

; Pseudo-random seed
rand_seed       dw 0

; --- Procedures ---

;================================================================;
; PROCEDURE: delay
; Controls the speed of the game.
;================================================================;
delay:
    mov cx, 0x3000  ; Adjusted speed (Lower = Faster)
d1: 
    push cx
    mov cx, 10
d2: loop d2
    pop cx
    loop d1
    ret

;================================================================;
; PROCEDURE: rand_num
; Generates a simple pseudo-random number 0-255 in AL
;================================================================;
rand_num:
    push dx
    push cx
    mov ax, [rand_seed]
    mov dx, 100
    add ax, dx
    add ax, [0x046C] ; Read timer tick count for entropy
    mov [rand_seed], ax
    pop cx
    pop dx
    ret

;================================================================;
; PROCEDURE: draw_background_static
; Draws the grass and the road borders ONCE.
;================================================================;
draw_background_static:
    mov ax, 0xb800
    mov es, ax
    xor di, di
    
    mov cx, 25      ; 25 Rows
draw_bg_loop:
    push cx
    
    ; 1. Left Grass (Green)
    mov ax, 0x2020  ; Green background space
    mov cx, 15
    rep stosw
    
    ; 2. Left Road Border
    mov ax, 0x4020  ; Red Border
    mov cx, 1
    rep stosw
    
    ; 3. Road Surface (Grey)
    mov ax, 0x0720  ; Grey text on Black background
    mov cx, 48
    rep stosw
    
    ; 4. Right Road Border
    mov ax, 0x4020  ; Red Border
    mov cx, 1
    rep stosw
    
    ; 5. Right Grass (Green)
    mov ax, 0x2020
    mov cx, 15
    rep stosw
    
    pop cx
    loop draw_bg_loop
    ret

;================================================================;
; PROCEDURE: scroll_road_down
; Moves the road area (Col 15 to 65) DOWN by 1 row.
; This creates the forward movement effect.
;================================================================;
scroll_road_down:
    mov ah, 0x07    ; 07 = SCROLL DOWN
    mov al, 0x01    ; 1 line
    mov bh, 0x07    ; Fill attribute (Standard Grey Road)
    mov ch, 0       ; Top Row
    mov cl, 15      ; Left Col
    mov dh, 24      ; Bottom Row
    mov dl, 65      ; Right Col
    int 0x10
    ret

;================================================================;
; PROCEDURE: draw_top_strip
; After scrolling down, the top row is black. 
; We must paint the road and new road lines there.
;================================================================;
draw_top_strip:
    mov ax, 0xb800
    mov es, ax
    
    ; 1. Paint the top row of the road Grey
    mov di, (0 * 80 + 16) * 2 
    mov cx, 48
    mov ax, 0x0720  ; Road Color
    rep stosw

    ; 2. Draw Side Borders (Alternating Red/White)
    mov ax, [road_pattern]
    test ax, 4      ; Check bit to alternate colors
    jz .red_border
    mov ax, 0x7020  ; White background space
    jmp .draw_b
.red_border:
    mov ax, 0x4020  ; Red background space
.draw_b:
    mov [es: (0*80+15)*2], ax ; Left Border
    mov [es: (0*80+65)*2], ax ; Right Border

    ; 3. Draw Center Line (Animates the movement)
    mov ax, [road_pattern]
    and ax, 3       ; Modulo 4
    cmp ax, 2
    jae .no_line    ; If 2 or 3, don't draw (Gap)

    ; Draw White Line in middle
    mov di, (0 * 80 + 40) * 2
    mov ax, 0x7020  ; White background
    mov [es:di], ax
    mov [es:di+2], ax

.no_line:
    inc word [road_pattern] ; Advance animation frame
    ret

;================================================================;
; PROCEDURE: clear_player_smear
; CRITICAL: Clears the area where the player is and will be
; to prevent "ghosting" or smearing effects.
;================================================================;
clear_player_smear:
    mov ax, 0xb800
    mov es, ax
    
    ; 1. Clear the line BELOW the player (where the previous frame moved to)
    mov di, (19 * 80 + 30) * 2 
    mov cx, 20      ; Width to clear
    mov ax, 0x0720  ; Road Grey
    rep stosw
    
    ; 2. Clear the CURRENT player position area
    mov di, [player_pos]
    sub di, 4       ; Slight margin
    mov cx, 30      ; Clear wider area
    mov ax, 0x0720
    
    ; Clear 5 rows (Car Height)
    mov dx, 5
.clear_loop:
    push cx
    push di
    rep stosw
    pop di
    pop cx
    add di, 160
    dec dx
    jnz .clear_loop
    ret

;================================================================;
; PROCEDURE: draw_car
; Draws a detailed car.
; Input: DI = Top Left Position, BL = Color Attribute
;================================================================;
draw_car:
    mov ax, 0xb800
    mov es, ax
    
    push di
    ; Row 1: Tires Top
    add di, 2
    mov ax, 0x08DB ; Grey Tire (Foreground 8 on Black)
    mov [es:di], ax
    add di, 10
    mov [es:di], ax
    
    pop di
    push di
    add di, 160 ; Row 2: Body Main
    ; FIX: Use SPACE (0x20) instead of Block.
    ; This allows the Background color in BL to show.
    mov ah, bl   ; Color (e.g. Red Background)
    mov al, 0x20 ; Space char
    mov cx, 6
    rep stosw
    
    pop di
    push di
    add di, 320 ; Row 3: Windshield/Center
    add di, 2   ; Indent
    mov ah, 0x0F ; White Text on Black BG
    mov al, 0xB1 ; Dotted block (looks like glass)
    mov cx, 4
    rep stosw
    
    pop di
    add di, 480 ; Row 4: Tires Bottom
    add di, 2
    mov ax, 0x08DB ; Grey Tire
    mov [es:di], ax
    add di, 10
    mov [es:di], ax
    ret

;================================================================;
; PROCEDURE: spawn_logic
; Decides if we should print an obstacle, coin, or fuel at TOP.
;================================================================;
spawn_logic:
    ; --- Obstacles (Red Cars) ---
    dec word [timer_obstacle]
    jnz .check_coin
    
    ; Reset timer
    mov word [timer_obstacle], 40 ; Frequency of cars
    
    ; Pick Random Lane
    call rand_num
    test al, 1
    jz .obs_left
    mov di, (0 * 80 + 50) * 2 ; Right Lane
    jmp .draw_obs
.obs_left:
    mov di, (0 * 80 + 35) * 2 ; Left Lane
.draw_obs:
    ; FIX: 0x40 is Red Background, Black Foreground.
    ; Combined with Space char in draw_car, this makes a RED car.
    mov bl, 0x40 
    call draw_car
    jmp .done_spawn

    ; --- Coins ($) ---
.check_coin:
    dec word [timer_coin]
    jnz .check_fuel
    mov word [timer_coin], 60
    
    call rand_num
    and al, 0x1F
    add al, 25    ; Offset to fit in road
    xor ah, ah
    shl ax, 1     ; Multiply by 2
    mov di, ax    ; Row 0
    
    mov ax, 0x0E24 ; Yellow '$'
    mov [es:di], ax
    jmp .done_spawn

    ; --- Fuel (F) ---
.check_fuel:
    dec word [timer_fuel]
    jnz .done_spawn
    mov word [timer_fuel], 150
    
    call rand_num
    test al, 1
    jz .fuel_left
    mov di, (0 * 80 + 48) * 2
    jmp .draw_fuel
.fuel_left:
    mov di, (0 * 80 + 38) * 2
.draw_fuel:
    mov ax, 0x0F46 ; White 'F'
    mov [es:di], ax

.done_spawn:
    ret

;================================================================;
; MAIN PROGRAM
;================================================================;
start:
    ; Set Video Mode 80x25
    mov ax, 0x0003
    int 0x10
    
    ; Hide Cursor
    mov ah, 0x01
    mov ch, 0x20
    int 0x10

    call draw_background_static

game_loop:
    call delay
    
    ; 1. Move the World Down
    call scroll_road_down
    
    ; 2. Draw new road/lines at the top
    call draw_top_strip
    
    ; 3. Spawn new items at the top
    call spawn_logic
    
    ; 4. Clear Player Area (Prevent Smearing)
    call clear_player_smear
    
    ; 5. Draw Player Car
    mov di, [player_pos]
    mov bl, 0x10 ; Blue Background (0x10)
    call draw_car

    jmp game_loop

    ; Exit
    mov ax, 0x4c00
    int 0x21