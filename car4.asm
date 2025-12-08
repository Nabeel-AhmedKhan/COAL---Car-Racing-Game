[org 0x100]
jmp start

; --- Variables ---
; Player is fixed at Row 18, Col 37
player_pos      dw (18 * 80 + 37) * 2 

; Timers (Count down)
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
;================================================================;
delay:
    mov cx, 0x3000
d1: 
    push cx
    mov cx, 10
d2: loop d2
    pop cx
    loop d1
    ret

;================================================================;
; PROCEDURE: rand_num
;================================================================;
rand_num:
    push dx
    push cx
    mov ax, [rand_seed]
    mov dx, 100
    add ax, dx
    add ax, [0x046C]
    mov [rand_seed], ax
    pop cx
    pop dx
    ret

;================================================================;
; PROCEDURE: draw_background_static
;================================================================;
draw_background_static:
    mov ax, 0xb800
    mov es, ax
    xor di, di
    
    mov cx, 25
draw_bg_loop:
    push cx
    
    mov ax, 0x2020  ; Green background space
    mov cx, 15
    rep stosw
    
    mov ax, 0x4020  ; Red Border (Col 15)
    mov cx, 1
    rep stosw
    
    mov ax, 0x0720  ; Grey Road (Col 16-63)
    mov cx, 48
    rep stosw
    
    mov ax, 0x4020  ; Red Border (Col 64)
    mov cx, 1
    rep stosw
    
    mov ax, 0x2020  ; Green background space
    mov cx, 15
    rep stosw
    
    pop cx
    loop draw_bg_loop
    ret

;================================================================;
; PROCEDURE: draw_ui_static
; Draws the UI (Fuel and Lives) on the left grass area
;================================================================;
draw_ui_static:
    mov ax, 0xb800
    mov es, ax

    ; --- Draw FUEL Label at Row 4, Col 2 ---
    mov di, (4 * 80 + 2) * 2
    mov ah, 0x2F ; Attribute: White text (F) on Green background (2)
    
    mov al, 'F'
    mov [es:di], ax
    mov al, 'U'
    mov [es:di+2], ax
    mov al, 'E'
    mov [es:di+4], ax
    mov al, 'L'
    mov [es:di+6], ax

    ; --- Draw Full Fuel Bar at Row 5, Col 2 ---
    mov di, (5 * 80 + 2) * 2
    mov ah, 0x60 ; CHANGED: Attribute 0x60 = Brown Background (6), Black Text (0)
    mov al, 0x20 ; Char: Space
    mov cx, 10   ; Length of bar
    rep stosw    ; Draw 10 blocks of brown

    ; --- Draw LIVES Label at Row 8, Col 2 ---
    mov di, (8 * 80 + 2) * 2
    mov ah, 0x2F ; White text on Green bg
    
    mov al, 'L'
    mov [es:di], ax
    mov al, 'I'
    mov [es:di+2], ax
    mov al, 'V'
    mov [es:di+4], ax
    mov al, 'E'
    mov [es:di+6], ax
    mov al, 'S'
    mov [es:di+8], ax

    ; --- Draw 3 Hearts at Row 9, Col 2 ---
    mov di, (9 * 80 + 2) * 2
    mov ah, 0x24 ; Attribute: Red Text (4) on Green Background (2)
    mov al, 0x03 ; Char: Heart symbol (ASCII 3)
    
    mov [es:di], ax     ; Heart 1
    mov [es:di+2], ax   ; Heart 2
    mov [es:di+4], ax   ; Heart 3

    ret

;================================================================;
; PROCEDURE: scroll_road_down
;================================================================;
scroll_road_down:
    mov ah, 0x07    ; 07 = SCROLL DOWN
    mov al, 0x01    ; 1 line
    mov bh, 0x07    ; Fill attribute (Standard Grey Road)
    mov ch, 0       ; Top Row
    mov cl, 16      ; Left Col (Road start)
    mov dh, 24      ; Bottom Row
    mov dl, 63      ; Right Col (Road end)
    int 0x10
    ret

;================================================================;
; PROCEDURE: draw_top_strip
;================================================================;
draw_top_strip:
    mov ax, 0xb800
    mov es, ax
    
    ; Redraws the blank road at Row 0
    mov di, (0 * 80 + 16) * 2 
    mov cx, 48
    mov ax, 0x0720  ; Road Color
    rep stosw

    ; Check if we should draw the dashed lines this frame
    mov ax, [road_pattern]
    and ax, 3
    cmp ax, 2
    jae .no_line ; Skip drawing lines if pattern is 2 or 3

    ; --- Draw TWO lines, 2 chars wide ---
    mov ax, 0x7020  ; White background
    
    ; Draw Line 1 (at Col 31, 32)
    mov di, (0 * 80 + 31) * 2
    mov [es:di], ax
    mov [es:di+2], ax

    ; Draw Line 2 (at Col 47, 48)
    mov di, (0 * 80 + 47) * 2
    mov [es:di], ax
    mov [es:di+2], ax

.no_line:
    inc word [road_pattern]
    ret

;================================================================;
; PROCEDURE: clear_player_smear
;================================================================;
clear_player_smear:
    mov ax, 0xb800
    mov es, ax
    
    mov di, [player_pos] ; Starts at Row 18, Col 37
    
    sub di, 6       ; Start clearing at Col 34
    mov cx, 12      ; Clear 12 chars wide (Col 34 to 45)
    mov ax, 0x0720  ; Road Grey
    
    mov dx, 6       ; Clear 6 rows to handle the longer car + movement
.clear_loop:
    push cx
    push di
    rep stosw
    pop di
    pop cx
    add di, 160 ; Go to next line
    dec dx
    jnz .clear_loop
    ret

;================================================================;
; PROCEDURE: draw_car
; Draws a 4-row tall rectangle with 4 white corners
;================================================================;
draw_car:
    mov ax, 0xb800
    mov es, ax
    
    ; DI = Top Left Position, BL = Body Color Attribute
    
    ; --- Row 1: Top Wheels (Corners) and Body ---
    push di
    mov ax, 0x7020  ; White Wheel (White BG 0x70)
    mov [es:di], ax ; Top-Left Wheel
    
    add di, 2
    
    mov ah, bl      ; Body color
    mov al, 0x20    ; Space char
    mov cx, 4       ; 4 solid center blocks
    rep stosw
    
    mov ax, 0x7020  ; White Wheel
    mov [es:di], ax ; Top-Right Wheel
    pop di
    add di, 160     ; Move to Row 2

    ; --- Row 2: Solid Body (No wheels, just rectangle body) ---
    push di
    mov ah, bl      ; Body color
    mov al, 0x20    ; Space
    mov cx, 6       ; Full width solid body
    rep stosw
    pop di
    add di, 160     ; Move to Row 3

    ; --- Row 3: Solid Body (No wheels, just rectangle body) ---
    push di
    mov ah, bl      ; Body color
    mov al, 0x20    ; Space
    mov cx, 6       ; Full width solid body
    rep stosw
    pop di
    add di, 160     ; Move to Row 4
    
    ; --- Row 4: Bottom Wheels (Corners) and Body ---
    push di
    mov ax, 0x7020  ; White Wheel (White BG 0x70)
    mov [es:di], ax ; Bottom-Left Wheel
    
    add di, 2
    
    mov ah, bl      ; Body color
    mov al, 0x20    ; Space char
    mov cx, 4       ; 4 solid center blocks
    rep stosw
    
    mov ax, 0x7020  ; White Wheel
    mov [es:di], ax ; Bottom-Right Wheel
    pop di
    
    ret

;================================================================;
; PROCEDURE: spawn_logic
;================================================================;
spawn_logic:
    ; --- Obstacles (Blue Cars) ---
    dec word [timer_obstacle]
    jnz .check_coin
    
    mov word [timer_obstacle], 40
    
    call rand_num
    cmp al, 128
    jb .obs_left
    
    ; --- Spawn in Lane 3 (Right) - Centered ---
    mov di, (0 * 80 + 53) * 2
    jmp .draw_obs
.obs_left:
    ; --- Spawn in Lane 1 (Left) - Centered ---
    mov di, (0 * 80 + 20) * 2

.draw_obs:
    ; Call draw_car for obstacles
    mov bl, 0x10 ; Blue Background color for obstacles
    call draw_car
    
    jmp .done_spawn

    ; --- Coins ($) ---
.check_coin:
    dec word [timer_coin]
    jnz .check_fuel
    mov word [timer_coin], 60
    
    call rand_num
    and al, 0x2F 
    add al, 16   
    xor ah, ah
    shl ax, 1
    mov di, ax
    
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
    mov di, (0 * 80 + 43) * 2
    jmp .draw_fuel
.fuel_left:
    mov di, (0 * 80 + 34) * 2
.draw_fuel:
    mov ax, 0x0F46 ; White 'F'
    mov [es:di], ax

.done_spawn:
    ret

;================================================================;
; MAIN PROGRAM
;================================================================;
start:
    ; Set video mode 3 (80x25 text)
    mov ax, 0x0003
    int 0x10
    
    ; Hide cursor
    mov ah, 0x01
    mov ch, 0x20
    int 0x10

    ; Draw the static grass and borders
    call draw_background_static
    
    ; Draw the UI (Fuel and Lives)
    call draw_ui_static

game_loop:
    call delay
    
    call scroll_road_down
    
    call draw_top_strip
    
    call spawn_logic
    
    call clear_player_smear
    
    ; Redraw the player car
    mov di, [player_pos]
    mov bl, 0x40 ; Red Background (0x40) for player car
    call draw_car

    jmp game_loop

    ; Exit
    mov ax, 0x4c00
    int 0x21