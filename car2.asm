[org 0x100]
jmp start
; --- Variables for car positions ---
; Car is 6 wide.
; Middle Lane (32-44), Center=38. Start at 38-(6/2) = 35
player_top_left dw (18 * 80 + 35) * 2 ; 2950
; Right Lane (47-59), Center=53. Start at 53-(6/2) = 50
obstacle_top_left dw (5 * 80 + 50) * 2 ; 900
road_marks dw 60 ; Road marks start (Col 30 * 2)
; --- Procedures ---
; Note: This clear_screen is not called,
; but kept for potential future use.
clear_screen:
    mov ax, 0xb800
    mov es, ax
    mov si, 0
    mov cx, 2000 ; 25 rows * 80 cols = 2000 words
    mov ax, 0x0720 ; Black background, grey text
    cld
    rep stosw
    ret
draw_tree:
    mov ax, 0B800h
    mov es, ax
    ;drawing land / mitti
    mov ax, 0x6020 ; Switched back to 0x6020 (Brown/Orange)
    mov dx, 25
    mov di, 0
l5:
    mov cx, 15 ; Left side grass
    rep stosw
    add di, 98 ; Skip road (80-15-16 = 49 * 2 = 98)
    mov cx, 16 ; Right side grass
    rep stosw
    dec dx
    jnz l5
ret
draw_road:
    ; white lines on road
    mov di, [road_marks]
    mov ax, 0xb800
    mov es, ax
    mov ax, 0x7020 ; Grey on Black ' '
    cld
   
    mov dx, 9
l2:
    mov bx, 3
l3:
    mov cx, 2
    cld
    rep stosw
    mov cx, 2
    add di, 30 ; Gap between center lines
    cld
    rep stosw
    add di, 122 ; Go to next line
   
    dec bx
    jnz l3
   
    add di, 320 ;; skip 2 next rows
    dec dx
    jnz l2
   
    ; road boundaries , red white altering
    mov di, [road_marks]
    sub di, 30 ; Move to col 15 (60 - 30 = 30 bytes)
    mov ax, 0xb800
    mov es, ax
    cld
   
    mov dx, 13
l4:
    mov ax, 0x4020 ; red box
    mov cx, 2
    cld
    rep stosw
    mov cx, 2
    add di, 90 ; Go to other side of road (col 60)
    cld
    rep stosw
   
    mov ax, 0x7020 ; then white box
    add di, 62
    mov cx, 2
    cld
    rep stosw
    mov cx, 2
    add di, 90 ; Go to other side (col 60)
    cld
    rep stosw
    add di, 62 ; (160 - 4 - 90 - 4) = 62
    dec dx
    jnz l4
   
    ret
   
;================================================================;
; PROCEDURE: draw_player_car (BLUE)
; Draws a 6-wide, 5-high BLUE car
;================================================================;
draw_player_car:
    mov ax, 0xb800
    mov es, ax
    cld
   
    ; Row 1: Body
    mov di, [player_top_left]
    mov ax, 0x1020 ; Blue body
    mov cx, 6
    rep stosw
    add di, 148 ; 160 (full line) - 12 (car width) = 148
       
    ; Row 2: Body
    mov ax, 0x1020 ; Blue body
    mov cx, 6
    rep stosw
    add di, 148
       
    ; Row 3: Body
    mov ax, 0x1020 ; Blue body
    mov cx, 6
    rep stosw
    add di, 148
       
    ; Row 4: Body
    mov ax, 0x1020 ; Blue body
    mov cx, 6
    rep stosw
    add di, 148
       
    ; Row 5: Body
    mov ax, 0x1020 ; Blue body
    mov cx, 6
    rep stosw
    ; add di, 148 ; Not needed for last line
       
    ret
;================================================================;
; PROCEDURE: draw_obstacle_car (RED)
; Draws a 6-wide, 5-high RED car
;================================================================;
draw_obstacle_car:
    mov ax, 0xb800
    mov es, ax
    cld
    ; Row 1: Body
    mov di, [obstacle_top_left]
    mov ax, 0x4020 ; Red body
    mov cx, 6
    rep stosw
    add di, 148 ; 160 (full line) - 12 (car width) = 148
       
    ; Row 2: Body
    mov ax, 0x4020 ; Red body
    mov cx, 6
    rep stosw
    add di, 148
       
    ; Row 3: Body
    mov ax, 0x4020 ; Red body
    mov cx, 6
    rep stosw
    add di, 148
       
    ; Row 4: Body
    mov ax, 0x4020 ; Red body
    mov cx, 6
    rep stosw
    add di, 148
       
    ; Row 5: Body
    mov ax, 0x4020 ; Red body
    mov cx, 6
    rep stosw
    ; add di, 148 ; Not needed for last line
       
    ret
;================================================================;
; MAIN PROGRAM START
;================================================================;
start:
    ; 1. Set video mode (clears screen)
    mov ah, 0x00
    mov al, 0x03 ; 80x25 16-color text mode
    int 0x10
    ; 2. Hide cursor
    mov ah, 0x01
    mov ch, 00100000b
    int 0x10
   
    ; 3. Draw all static elements
    call draw_road
    call draw_tree
    call draw_player_car
    call draw_obstacle_car
   
; 4. Infinite loop for static screen
scroll_loop:
    jmp scroll_loop
   
finish_program:
    ; Restore video mode (clears screen)
    mov ah, 0x00
    mov al, 0x03
    int 0x10
   
    ; Show cursor
    mov ah, 0x01
    mov ch, 00000110b
    int 0x10
    ; Exit to DOS
    mov ax, 4C00h
    int 21h